// v2 (2026-12-16): AudioChunk에 fallback(WAV로 다시 만들기)을 추가했다.
//   조각을 Opus로 압축해 보내다가 AI가 그 형식을 못 읽으면 WAV로 다시 보낸다.
// v3 (2026-12-16): 동시 받아쓰기 수를 --dart-define=TRANSCRIBE_CONCURRENCY로 바꿀 수 있게 했다(기본 4).
//   PreparedAudio가 조각마다 Future를 갖게 해, 압축이 끝난 조각부터 바로 받아쓰게 했다.
// v5 (2026-12-16): 동시 받아쓰기 기본값을 4에서 6으로 올렸다(받아쓰기 시간 단축).
import 'dart:typed_data';

import 'chunk_plan.dart';

/// 이 크기 이하·이 길이 이하 파일은 원본 그대로 Gemini에 보낸다.
/// 요청 한도는 약 20MB이고 base64로 보내면 4/3배가 되므로 14MB로 둔다.
const inlineLimitBytes = 14 * 1024 * 1024;

/// 원본 그대로 한 번에 보내는 최대 길이(초). 이보다 길면 나눠서 동시에 받아쓰는 게 빠르다.
const inlineMaxDurationSec = minChunkSeconds * 2;

/// 동시에 받아쓰는 조각 수(기본 6개). 분당 한도에 걸리면 1분 뒤 한 번 더 시도한다.
/// 빌드할 때 --dart-define=TRANSCRIBE_CONCURRENCY=6 처럼 바꿀 수 있다(1 미만이면 1).
const _concurrencySetting = int.fromEnvironment(
  'TRANSCRIBE_CONCURRENCY',
  defaultValue: 6,
);
const transcribeConcurrency = _concurrencySetting < 1 ? 1 : _concurrencySetting;

/// 디코딩해 자를 때의 표본화율과 가장 긴 조각 길이(초).
const targetSampleRate = 16000;
const chunkSeconds = maxChunkSeconds;

/// 브라우저 메모리 보호를 위한 최대 길이(초).
const maxDurationSec = 7200;

class AudioChunk {
  final Uint8List bytes;
  final String mimeType;

  /// 압축한 조각을 AI가 읽지 못할 때 보낼 무압축(WAV) 조각을 만든다. 없으면 null.
  final Future<AudioChunk> Function()? fallback;
  const AudioChunk(this.bytes, this.mimeType, {this.fallback});
}

class PreparedAudio {
  /// 조각마다 준비(압축)가 끝나면 완료되는 Future. 앞 조각부터 준비된다.
  final List<Future<AudioChunk>> pending;
  final int? durationSec;

  /// 이미 준비된 조각들.
  PreparedAudio(List<AudioChunk> chunks, {this.durationSec})
    : pending = [for (final c in chunks) Future.value(c)];

  /// 준비 중인 조각들. 받아쓰기는 준비된 조각부터 시작한다.
  PreparedAudio.pending(this.pending, {this.durationSec});

  int get length => pending.length;
}

abstract class AudioPreparer {
  Future<PreparedAudio> prepare(Uint8List bytes, String fileName);
}

class AudioTooLongException implements Exception {
  const AudioTooLongException();
  String get message => '2시간 이하의 음성만 처리할 수 있습니다';
  @override
  String toString() => message;
}

String mimeTypeFor(String fileName) {
  final ext = fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : '';
  return switch (ext) {
    'mp3' => 'audio/mpeg',
    'm4a' => 'audio/mp4',
    'wav' => 'audio/wav',
    'webm' => 'audio/webm',
    'ogg' || 'opus' => 'audio/ogg',
    'aac' => 'audio/aac',
    'mp4' => 'video/mp4',
    _ => 'application/octet-stream',
  };
}

const maxUploadMb = 150;
const allowedAudioExtensions = [
  'webm',
  'm4a',
  'mp3',
  'wav',
  'ogg',
  'opus',
  'aac',
  'mp4',
];

/// 올릴 수 없는 파일이면 안내 문구, 괜찮으면 null.
String? validateAudioFile(String fileName, int sizeBytes) {
  final ext = fileName.contains('.')
      ? fileName.split('.').last.toLowerCase()
      : '';
  if (!allowedAudioExtensions.contains(ext)) return '지원하지 않는 파일 형식입니다';
  if (sizeBytes <= 0) return '빈 파일입니다';
  if (sizeBytes > maxUploadMb * 1024 * 1024) {
    final size = (sizeBytes / 1024 / 1024).toStringAsFixed(0);
    return '파일이 너무 큽니다 (${size}MB, 최대 ${maxUploadMb}MB).';
  }
  return null;
}

enum AudioPlan { inline, chunk, tooLong }

/// 파일 크기와 (알면) 길이로 처리 방법을 정한다.
AudioPlan planAudio(int sizeBytes, int? durationSec) {
  if (durationSec != null && durationSec > maxDurationSec) {
    return AudioPlan.tooLong;
  }
  if (durationSec != null &&
      durationSec <= inlineMaxDurationSec &&
      sizeBytes <= inlineLimitBytes) {
    return AudioPlan.inline;
  }
  return AudioPlan.chunk;
}
