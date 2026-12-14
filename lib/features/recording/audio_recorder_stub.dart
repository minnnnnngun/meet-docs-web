import '../processing/ai/errors.dart';
import 'audio_recorder.dart';

AudioRecorder createAudioRecorder() => _Unsupported();

class _Unsupported implements AudioRecorder {
  @override
  Future<void> start() async =>
      throw const UserFacingException('이 환경에서는 녹음할 수 없습니다');

  @override
  Future<RecordedAudio> stop() => throw UnsupportedError('녹음 불가');

  @override
  Future<void> cancel() async {}
}
