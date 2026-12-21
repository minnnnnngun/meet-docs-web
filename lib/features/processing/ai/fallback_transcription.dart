// v11 (2026-12-21): writeJson은 일반 모델에 맡긴다.
// v5 (2026-12-16): 앞부분·뒷부분 정리 정보(firstPart, earlier)를 그대로 넘긴다.
// v3 (2026-12-16): analyzeRaw의 onPartial 인자를 받는다(Gemini는 한 번에 돌려주므로 쓰지 않는다).
import '../audio/audio_preparer.dart';
import '../../meeting/model/meeting_model.dart';
import 'ai_client.dart';
import 'json_writer.dart';
import 'errors.dart';

/// 받아쓰기는 무료 한도가 넉넉한 전용 모델을 먼저 쓰고,
/// 지원되지 않거나 한도에 걸리거나 빈 결과면 일반 모델로 받아쓴다.
/// 정리(analyzeRaw)는 항상 일반 모델이 한다.
class FallbackTranscription implements AiClient, JsonWriter {
  FallbackTranscription({required this.dedicated, required this.general});

  final Future<String> Function(AudioChunk chunk) dedicated;
  final AiClient general;

  /// 전용 모델이 이 환경에서 동작하지 않으면 true — 이후로는 바로 일반 모델을 쓴다.
  bool _dedicatedUnavailable = false;

  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) async {
    if (!_dedicatedUnavailable) {
      try {
        final text = await dedicated(chunk);
        if (text.trim().isNotEmpty) return text;
      } on RateLimitException {
        // 이번 조각만 일반 모델로. 다음 조각은 다시 전용 모델을 시도한다.
      } catch (_) {
        _dedicatedUnavailable = true;
      }
    }
    return general.transcribe(chunk, previousTail: previousTail, terms: terms);
  }

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
    List<String> terms = const [],
    void Function(String text)? onPartial,
    void Function(String engine)? onEngine,
    bool firstPart = false,
    List<AgendaItem> earlier = const [],
  }) => general.analyzeRaw(
    rawText,
    sectionTitles,
    participants: participants,
    terms: terms,
    onEngine: onEngine,
    firstPart: firstPart,
    earlier: earlier,
  );

  @override
  Future<String> writeJson(String prompt) {
    final g = general;
    if (g is JsonWriter) return (g as JsonWriter).writeJson(prompt);
    throw UnsupportedError('글을 쓸 AI가 없어요');
  }
}
