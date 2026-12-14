import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'audio_recorder_stub.dart'
    if (dart.library.js_interop) 'audio_recorder_web.dart';

class RecordedAudio {
  const RecordedAudio(this.bytes, this.extension);
  final Uint8List bytes;

  /// 파일 확장자(webm, m4a 등).
  final String extension;
}

/// 마이크로 회의를 녹음한다.
abstract class AudioRecorder {
  /// 마이크를 쓸 수 없으면 UserFacingException.
  Future<void> start();
  Future<RecordedAudio> stop();
  Future<void> cancel();
}

/// 녹음기를 새로 만든다(녹음 한 번에 하나).
final audioRecorderProvider = Provider<AudioRecorder Function()>(
  (ref) => createAudioRecorder,
);
