// v7 (2026-12-16): 새 파일. 브라우저 밖(테스트 등)에서는 이 실행 동안만 기억한다.
final _memory = <String, String>{};

String? readPref(String key) => _memory[key];

void writePref(String key, String value) => _memory[key] = value;
