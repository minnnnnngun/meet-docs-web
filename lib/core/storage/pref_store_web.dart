// v7 (2026-12-16): 새 파일. localStorage에 설정값을 기억한다.
import 'package:web/web.dart' as web;

String? readPref(String key) {
  try {
    return web.window.localStorage.getItem(key);
  } catch (_) {
    return null; // 개인정보 보호 모드 등에서 막혀 있으면 기억하지 않는다.
  }
}

void writePref(String key, String value) {
  try {
    web.window.localStorage.setItem(key, value);
  } catch (_) {}
}
