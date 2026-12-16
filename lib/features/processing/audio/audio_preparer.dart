import 'dart:typed_data';

import 'chunk_plan.dart';

/// 이 크기 이하·이 길이 이하 파일은 원본 그대로 Gemini에 보낸다.
/// 요청 한도는 약 20MB이고 base64로 보내면 4/3배가 되므로 14MB로 둔다.
const inlineLimitBytes = 14 * 1024 * 1024;

/// 원본 그대로 한 번에 보내는 최대 길이(초). 이보다 길면 나눠서 동시에 받아쓰는 게 빠르다.
const inlineMaxDurationSec = minChunkSeconds * 2;

/// 동시에 받아쓰는 조각 수. 무료 등급 분당 한도에 덜 걸리도록 3개로 둔다.
const transcribeConcurrency = 4;

/// 디코딩해 자를 때의 표본화율과 가장 긴 조각 길이(초).
const targetSampleRate = 16000;
const chunkSeconds = maxChunkSeconds;

/// 브라우저 메모리 보호를 위한 최대 길이(초).
const maxDurationSec = 7200;

class AudioChunk {
  final Uint8List bytes;
  final String mimeType;
  const AudioChunk(this.bytes, this.mimeType);
}

class PreparedAudio {
  final List<AudioChunk> chunks;
  final int? durationSec;
  const PreparedAudio(this.chunks, {this.durationSec});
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
