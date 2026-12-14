import 'dart:typed_data';

import 'audio_preparer.dart';

/// 웹이 아닌 환경(테스트 VM)용. 실제로 쓰이면 안 된다.
class WebAudioPreparer implements AudioPreparer {
  @override
  Future<PreparedAudio> prepare(Uint8List bytes, String fileName) =>
      throw UnsupportedError('음성 처리는 웹 브라우저에서만 지원합니다');
}
