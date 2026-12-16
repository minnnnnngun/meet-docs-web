// v3 (2026-12-16): analyzeRaw에 onPartial(생기는 대로 받은 정리 글)을 더했다.
import '../audio/audio_preparer.dart';

/// 받아쓰기와 안건 정리를 맡는 AI. 테스트에서는 가짜로 바꾼다.
abstract class AiClient {
  /// [terms]: 자주 쓰는 용어(표기 힌트).
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  });

  /// 정리 결과 JSON 텍스트(parseAgenda로 읽는다).
  /// [onEngine]: 실제로 정리한 곳(claude-fast | claude | gemini).
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
    void Function(String text)? onPartial,
    void Function(String engine)? onEngine,
  });
}
