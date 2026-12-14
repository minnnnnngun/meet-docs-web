import 'package:firebase_ai/firebase_ai.dart';

import '../audio/audio_preparer.dart';
import 'ai_client.dart';
import 'errors.dart';
import 'prompts.dart';

const geminiModel = String.fromEnvironment(
  'GEMINI_MODEL',
  defaultValue: 'gemini-3.8-flash',
);

/// Firebase AI Logic(Gemini Developer API). 키는 Firebase가 관리한다.
class FirebaseAiClient implements AiClient {
  FirebaseAiClient()
    : _transcriber = FirebaseAI.googleAI().generativeModel(
        model: geminiModel,
        // 받아쓰기는 생각(thinking) 토큰이 필요 없고 출력 한도만 깎는다.
        generationConfig: GenerationConfig(
          thinkingConfig: ThinkingConfig.withThinkingLevel(
            ThinkingLevel.low, // 3.8-flash는 MINIMAL을 받지 않는다
          ),
        ),
      ),
      _analyzer = FirebaseAI.googleAI().generativeModel(
        model: geminiModel,
        generationConfig: GenerationConfig(
          responseMimeType: 'application/json',
          responseSchema: _agendaSchema,
        ),
      );

  final GenerativeModel _transcriber;
  final GenerativeModel _analyzer;

  static final _strings = Schema.array(items: Schema.string());
  static final _agendaSchema = Schema.array(
    items: Schema.object(
      properties: {
        'agenda': Schema.string(),
        'content': Schema.string(nullable: true),
        'discussions': _strings,
        'speakerPoints': _strings,
        'decision': Schema.string(nullable: true),
        'completedItems': _strings,
        'actionItems': _strings,
      },
      optionalProperties: ['content', 'decision'],
    ),
  );

  @override
  Future<String> transcribe(AudioChunk chunk, {String? previousTail}) =>
      _call(_transcriber, [
        Content.multi([
          TextPart(transcribePrompt(previousTail: previousTail)),
          InlineDataPart(chunk.mimeType, chunk.bytes),
        ]),
      ]);

  @override
  Future<String> analyzeRaw(
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _call(_analyzer, [
    Content.text(
      analyzePrompt(rawText, sectionTitles, participants: participants),
    ),
  ]);

  Future<String> _call(GenerativeModel model, List<Content> prompt) async {
    try {
      return responseText(await model.generateContent(prompt));
    } on QuotaExceeded {
      throw const RateLimitException();
    } on FirebaseAIException catch (e) {
      if (e.message.contains('429') ||
          e.message.toLowerCase().contains('resource_exhausted')) {
        throw const RateLimitException();
      }
      rethrow;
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
