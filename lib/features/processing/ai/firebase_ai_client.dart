// v11 (2026-12-21): writeJson — HWP 양식 칸에 넣을 글을 쓴다([{label, text}]).
// v5 (2026-12-16): 앞부분·뒷부분 정리 정보(firstPart, earlier)를 지시에 넘긴다.
// v4 (2026-12-16): 스키마에서 speakerPoints(발언자별 정리)를 뺐다.
// v3 (2026-12-16): 정리 결과 스키마의 목록 필드에 개수 상한을 두었다.
import 'package:firebase_ai/firebase_ai.dart';
import '../../meeting/model/meeting_model.dart';

import '../audio/audio_preparer.dart';
import 'ai_client.dart';
import 'json_writer.dart';
import 'errors.dart';
import 'prompts.dart';
import 'quota.dart';

const geminiModel = String.fromEnvironment(
  'GEMINI_MODEL',
  defaultValue: 'gemini-3.8-flash',
);

/// 받아쓰기(전용 모델이 안 될 때)용 가벼운 모델. 무료 한도는 모델별이라
/// 정리 모델(geminiModel)과 한도를 나눠 쓴다.
const transcriberModel = String.fromEnvironment(
  'TRANSCRIBER_MODEL',
  defaultValue: 'gemini-3.5-flash-lite',
);

/// 받아쓰기 전용 모델(무료 한도가 일반 모델보다 넉넉하다). 지원되지 않으면
/// FallbackTranscription이 일반 모델로 바꾼다.
const transcribeModel = String.fromEnvironment(
  'TRANSCRIBE_MODEL',
  defaultValue: 'gemini-transcribe-1',
);

/// Firebase AI Logic(Gemini Developer API). 키는 Firebase가 관리한다.
class FirebaseAiClient implements AiClient, JsonWriter {
  FirebaseAiClient()
    // 받아쓰기: 생각(thinking) 수준은 모델마다 받는 값이 달라 기본값을 쓴다.
    : _transcriber = FirebaseAI.googleAI().generativeModel(
        model: transcriberModel,
      ),
      // 전용 모델은 지시문·생각 설정을 받지 않으므로 음성만 보낸다.
      _dedicated = FirebaseAI.googleAI().generativeModel(
        model: transcribeModel,
      ),
      _analyzer = FirebaseAI.googleAI().generativeModel(
        model: geminiModel,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: _agendaSchema,
        ),
      ),
      _writer = FirebaseAI.googleAI().generativeModel(
        model: geminiModel,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: Schema.array(
            items: Schema.object(
              properties: {'label': Schema.string(), 'text': Schema.string()},
            ),
          ),
        ),
      );

  final GenerativeModel _transcriber;
  final GenerativeModel _dedicated;
  final GenerativeModel _analyzer;

  /// HWP 양식 칸 글: [{label, text}].
  final GenerativeModel _writer;

  @override
  Future<String> writeJson(String prompt) =>
      _call(_writer, [Content.text(prompt)]);

  // v3 (2026-12-16): 목록 필드에 개수 상한(maxItems)을 둬 정리 결과를 짧게 한다.
  static Schema _strings(int max) =>
      Schema.array(items: Schema.string(), maxItems: max);
  static final _agendaSchema = Schema.array(
    items: Schema.object(
      properties: {
        'agenda': Schema.string(),
        'content': Schema.string(nullable: true),
        'discussions': _strings(maxDiscussions),
        'decision': Schema.string(nullable: true),
        'actionItems': _strings(maxActionItems),
      },
      optionalProperties: ['content', 'decision'],
    ),
  );

  @override
  Future<String> transcribe(
    AudioChunk chunk, {
    String? previousTail,
    List<String> terms = const [],
  }) => _call(_transcriber, [
    Content.multi([
      TextPart(transcribePrompt(previousTail: previousTail, terms: terms)),
      InlineDataPart(chunk.mimeType, chunk.bytes),
    ]),
  ]);

  /// 전용 모델로 받아쓰기(화자 표기 없이 받아쓴 글만 나온다).
  Future<String> transcribeDedicated(AudioChunk chunk) => _call(_dedicated, [
    Content.multi([InlineDataPart(chunk.mimeType, chunk.bytes)]),
  ]);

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
  }) {
    onEngine?.call('gemini');
    return _call(_analyzer, [
      Content.text(
        analyzePrompt(
          rawText,
          sectionTitles,
          participants: participants,
          terms: terms,
          firstPart: firstPart,
          earlier: earlier,
        ),
      ),
    ]);
  }

  Future<String> _call(GenerativeModel model, List<Content> prompt) async {
    try {
      return responseText(await model.generateContent(prompt));
    } on QuotaExceeded catch (e) {
      throw rateLimitFromMessage(e.message) ?? const RateLimitException();
    } on FirebaseAIException catch (e) {
      throw rateLimitFromMessage(e.message) ?? e;
    }
  }
}

/// 응답 텍스트. 출력 한도로 중간에 끊긴 응답은 조용히 쓰지 않고 오류로 알린다.
String responseText(GenerateContentResponse res) {
  final reason = res.candidates.isEmpty
      ? null
      : res.candidates.first.finishReason;
  if (reason == FinishReason.maxTokens) {
    throw const UserFacingException(
      'AI 응답이 길어 중간에 끊겼습니다. 더 짧은 음성으로 다시 시도해 주세요',
    );
  }
  return res.text ?? '';
}
