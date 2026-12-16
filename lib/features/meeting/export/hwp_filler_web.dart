import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../../processing/ai/errors.dart';

extension type _HwpModule._(JSObject _) implements JSObject {
  external JSPromise<JSUint8Array> fillHwp(
    JSString fieldsJson, [
    JSUint8Array? form,
    JSString? title,
  ]);
  external JSPromise<JSString> scanHwp(JSUint8Array form);
  external JSPromise<JSAny?> warmUp();
}

JSPromise<JSObject>? _module;

/// web/hwp/fill_hwp.js(rhwp 엔진)를 불러온다. 엔진이 커서(약 8MB) 처음 쓸 때만 내려받는다.
Future<T> _withModule<T>(Future<T> Function(_HwpModule m) run) async {
  final url = Uri.parse(web.document.baseURI).resolve('hwp/fill_hwp.js');
  try {
    final module = _HwpModule._(
      await (_module ??= importModule(url.toString().toJS)).toDart,
    );
    return await run(module);
  } catch (e) {
    _module = null; // 엔진을 못 불러왔으면 다음에 다시 시도한다.
    // JS 오류는 "Error: 메시지" 꼴이라 메시지만 보여 준다.
    throw UserFacingException(
      e.toString().replaceFirst(RegExp(r'^\w*Error:\s*'), ''),
    );
  }
}

/// HWP 양식의 칸을 채운다. [form]이 없으면 내장 버서커 회의록 양식.
/// [title]이 있으면 표 맨 위 제목 칸의 글을 바꾼다.
Future<Uint8List> fillHwpForm(
  Map<String, String> fields, {
  Uint8List? form,
  String? title,
}) => _withModule((m) async {
  final bytes = await m
      .fillHwp(jsonEncode(fields).toJS, form?.toJS, title?.toJS)
      .toDart;
  return bytes.toDart;
});

/// HWP 양식에서 이름 칸(오른쪽 칸이 비어 있는 칸) 목록을 읽는다.
Future<List<String>> scanHwpForm(Uint8List form) => _withModule((m) async {
  final json = (await m.scanHwp(form.toJS).toDart).toDart;
  return (jsonDecode(json) as List).map((e) => e.toString()).toList();
});

var _warmed = false;

/// HWP 엔진(약 8MB)과 기본 양식을 미리 받아 둔다. 실패해도 조용히 넘어간다
/// (실제로 내려받을 때 다시 시도한다).
void warmUpHwp() {
  if (_warmed) return;
  _warmed = true;
  Future<void>.delayed(const Duration(seconds: 2), () async {
    try {
      await _withModule((m) => m.warmUp().toDart);
    } catch (_) {
      _warmed = false;
    }
  });
}
