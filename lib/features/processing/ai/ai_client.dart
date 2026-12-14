import '../audio/audio_preparer.dart';

/// 받아쓰기와 안건 정리를 맡는 AI. 테스트에서는 가짜로 바꾼다.
abstract class AiClient {
  Future<String> transcribe(AudioChunk chunk, {String? previousTail});

  /// 정리 결과 JSON 텍스트(parseAgenda로 읽는다).
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  });
}
