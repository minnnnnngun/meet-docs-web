import 'dart:typed_data';

/// 브라우저 밖(테스트)에서는 HWP를 만들 수 없다.
Future<Uint8List> fillHwpForm(Map<String, String> fields) =>
    Future.error(UnsupportedError('HWP 파일은 브라우저에서만 만들 수 있습니다'));
