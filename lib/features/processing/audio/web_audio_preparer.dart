// v2 (2026-12-16): 조각을 16kHz WAV(초당 32KB) 대신 Opus(초당 약 3KB)로 압축해 보낸다.
//   7분 조각 13.4MB → 약 1.3MB. 업로드 시간이 약 10분의 1로 줄어든다.
//   브라우저가 Opus 인코딩을 지원하지 않으면 예전처럼 WAV로 보낸다.
// v3 (2026-12-16): 모든 조각을 다 압축한 뒤 시작하지 않고, 앞 조각부터 차례로 압축해
//   끝나는 대로 받아쓰기를 시작하게 했다(PreparedAudio.pending). 첫 조각 받아쓰기가
//   압축 전체 시간만큼 빨리 시작된다.
import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'audio_preparer.dart';
import 'chunk_plan.dart';
import 'opus_encoder_web.dart';
import 'silence_trimmer.dart';
import 'wav_encoder.dart';

/// 브라우저 Web Audio로 큰 음성을 16kHz 모노 WAV 조각으로 나눈다.
class WebAudioPreparer implements AudioPreparer {
  @override
  Future<PreparedAudio> prepare(Uint8List bytes, String fileName) async {
    // 메타데이터만 읽어 길이를 먼저 안다(전체 디코딩 전에 2시간 초과를 거른다).
    final probed = await _probeDuration(bytes, mimeTypeFor(fileName));
    switch (planAudio(bytes.length, probed)) {
      case AudioPlan.tooLong:
        throw const AudioTooLongException();
      case AudioPlan.inline:
        return PreparedAudio([
          AudioChunk(bytes, mimeTypeFor(fileName)),
        ], durationSec: probed);
      case AudioPlan.chunk:
        break;
    }

    // OfflineAudioContext의 sampleRate로 디코딩하면 브라우저가 그 표본화율로
    // 바꿔 준다. 길이 1은 디코딩에는 영향이 없다.
    final ctx = web.OfflineAudioContext(1.toJS, 1, targetSampleRate);
    // decodeAudioData는 넘긴 ArrayBuffer를 분리(detach)하므로 원본 전체 버퍼일 때만
    // 그대로 넘기고, 일부를 가리키는 view면 복사본을 넘긴다.
    final whole =
        bytes.offsetInBytes == 0 &&
        bytes.lengthInBytes == bytes.buffer.lengthInBytes;
    final source = whole ? bytes.buffer : Uint8List.fromList(bytes).buffer;
    final buffer = await ctx.decodeAudioData(source.toJS).toDart;
    final duration = buffer.duration.round();
    if (duration > maxDurationSec) throw const AudioTooLongException();

    // 긴 무음을 잘라 보내는 음성 길이(토큰)와 조각 수를 줄인다.
    final mono = trimSilence(_mixToMono(buffer), targetSampleRate);
    // 길이에 맞춰 조각 수를 정하고(동시 처리 자리를 꽉 채우게), 말 사이 조용한 곳에서 자른다.
    final count = adaptiveChunkCount(
      (mono.length / targetSampleRate).ceil(),
      concurrency: transcribeConcurrency,
    );
    // 앞 조각부터 하나씩 압축한다. 다 끝나기를 기다리지 않고 돌려주어,
    // 받아쓰기는 압축이 끝난 조각부터 바로 시작한다.
    final pending = <Future<AudioChunk>>[];
    Future<void> previous = Future.value();
    for (final (start, end) in quietChunkRanges(
      mono,
      targetSampleRate,
      count,
    )) {
      final chunk = previous.then(
        (_) => _encodeChunk(Float32List.sublistView(mono, start, end)),
      );
      pending.add(chunk);
      previous = chunk.then((_) {}, onError: (_) {});
    }
    return PreparedAudio.pending(pending, durationSec: duration);
  }

  /// 조각 하나를 Opus(Ogg)로 압축한다. 못 하면 WAV.
  Future<AudioChunk> _encodeChunk(Float32List samples) async {
    AudioChunk wav() =>
        AudioChunk(encodeWav16(samples, targetSampleRate), 'audio/wav');
    Uint8List? ogg;
    try {
      ogg = await encodeOggOpus(samples, targetSampleRate);
    } catch (_) {
      ogg = null;
    }
    if (ogg == null) return wav();
    return AudioChunk(ogg, 'audio/ogg', fallback: () async => wav());
  }

  /// <audio> 요소로 길이(초)를 읽는다. 알 수 없으면 null.
  Future<int?> _probeDuration(Uint8List bytes, String mimeType) async {
    final blob = web.Blob(
      [bytes.toJS].toJS,
      web.BlobPropertyBag(type: mimeType),
    );
    final url = web.URL.createObjectURL(blob);
    final audio = web.HTMLAudioElement()
      ..preload = 'metadata'
      ..src = url;
    final done = Completer<int?>();
    void finish(int? v) {
      if (!done.isCompleted) done.complete(v);
    }

    audio.onLoadedMetadata.first.then((_) {
      final d = audio.duration;
      finish(d.isFinite && d > 0 ? d.round() : null);
    });
    audio.onError.first.then((_) => finish(null));
    try {
      return await done.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () => null,
      );
    } finally {
      audio.src = '';
      web.URL.revokeObjectURL(url);
    }
  }

  Float32List _mixToMono(web.AudioBuffer buffer) {
    final channels = buffer.numberOfChannels;
    final first = buffer.getChannelData(0).toDart;
    if (channels == 1) return first;
    final mono = Float32List.fromList(first);
    for (var c = 1; c < channels; c++) {
      final data = buffer.getChannelData(c).toDart;
      for (var i = 0; i < mono.length; i++) {
        mono[i] += data[i];
      }
    }
    for (var i = 0; i < mono.length; i++) {
      mono[i] /= channels;
    }
    return mono;
  }
}
