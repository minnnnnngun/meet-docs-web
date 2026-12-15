import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'audio_preparer.dart';
import 'chunk_plan.dart';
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
    final chunks = [
      for (final (start, end) in quietChunkRanges(
        mono,
        targetSampleRate,
        count,
      ))
        AudioChunk(
          encodeWav16(
            Float32List.sublistView(mono, start, end),
            targetSampleRate,
          ),
          'audio/wav',
        ),
    ];
    return PreparedAudio(chunks, durationSec: duration);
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
