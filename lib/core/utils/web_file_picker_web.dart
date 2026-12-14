import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'picked_file.dart';

/// 브라우저 기본 `<input type="file">`로 파일 선택 + 바이트 읽기.
/// 취소하면 파일 대신 null을 반환한다.
Future<PickedFile?> pickFile(List<String> extensions) {
  final completer = Completer<PickedFile?>();
  void finish(PickedFile? v) {
    if (!completer.isCompleted) completer.complete(v);
  }

  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = extensions.map((e) => '.$e').join(',');
  const web.EventStreamProvider<web.Event>(
    'cancel',
  ).forTarget(input).listen((_) => finish(null));

  input.onChange.listen((_) {
    final file = input.files?.item(0);
    if (file == null) return finish(null);
    final reader = web.FileReader();
    web.EventStreamProviders.loadEvent.forTarget(reader).listen((_) {
      final result = reader.result;
      finish(
        result == null
            ? null
            : PickedFile(
                (result as JSArrayBuffer).toDart.asUint8List(),
                file.name,
              ),
      );
    });
    web.EventStreamProviders.errorEvent
        .forTarget(reader)
        .listen((_) => finish(null));
    reader.readAsArrayBuffer(file);
  });

  input.click();
  return completer.future;
}
