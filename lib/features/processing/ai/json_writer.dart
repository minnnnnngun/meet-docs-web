// v11 (2026-12-21): 새 파일. 지시를 주면 JSON 배열 글을 돌려주는 AI(HWP 양식 칸 쓰기 등).
abstract interface class JsonWriter {
  /// [prompt]에 맞는 JSON 배열 글. 실패하면 예외.
  Future<String> writeJson(String prompt);
}
