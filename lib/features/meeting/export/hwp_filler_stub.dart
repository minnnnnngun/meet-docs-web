import 'dart:typed_data';

UnsupportedError get _unsupported =>
    UnsupportedError('HWP 파일은 브라우저에서만 다룰 수 있습니다');

/// 브라우저 밖(테스트)에서는 HWP를 만들 수 없다.
Future<Uint8List> fillHwpForm(
  Map<String, String> fields, {
  Uint8List? form,
  String? title,
}) => Future.error(_unsupported);

/// 브라우저 밖(테스트)에서는 HWP 양식을 읽을 수 없다.
Future<List<String>> scanHwpForm(Uint8List form) => Future.error(_unsupported);

/// 브라우저 밖(테스트)에서는 할 일이 없다.
void warmUpHwp() {}
