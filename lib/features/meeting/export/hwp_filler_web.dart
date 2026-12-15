import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

extension type _HwpModule._(JSObject _) implements JSObject {
  external JSPromise<JSUint8Array> fillHwp(JSString fieldsJson);
}

JSPromise<JSObject>? _module;

/// web/hwp/fill_hwp.js(rhwp 엔진)로 버서커 회의록 HWP 양식의 칸을 채운다.
/// 엔진이 커서(약 11MB) 처음 내보낼 때만 내려받는다.
Future<Uint8List> fillHwpForm(Map<String, String> fields) async {
  final url = Uri.parse(web.document.baseURI).resolve('hwp/fill_hwp.js');
  final module = _HwpModule._(
    await (_module ??= importModule(url.toString().toJS)).toDart,
  );
  try {
    final bytes = await module.fillHwp(jsonEncode(fields).toJS).toDart;
    return bytes.toDart;
  } catch (_) {
    _module = null;
    rethrow;
  }
}
