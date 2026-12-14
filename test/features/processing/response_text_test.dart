import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/processing/ai/firebase_ai_client.dart';

GenerateContentResponse _res(String text, FinishReason reason) =>
    GenerateContentResponse([
      Candidate(Content.model([TextPart(text)]), null, null, reason, null),
    ], null);

void main() {
  test('정상 종료면 텍스트를 돌려준다', () {
    expect(responseText(_res('안녕', FinishReason.stop)), '안녕');
  });

  test('출력 한도로 끊기면 사용자용 오류', () {
    expect(
      () => responseText(_res('반쯤', FinishReason.maxTokens)),
      throwsA(
        isA<UserFacingException>().having(
          (e) => e.message,
          'message',
          'AI 응답이 길어 중간에 끊겼습니다. 더 짧은 음성으로 다시 시도해 주세요',
        ),
      ),
    );
  });

  test('기본 모델은 서비스 중인 gemini-3.8-flash다(2.5는 종료됨)', () {
    expect(geminiModel, 'gemini-3.8-flash');
  });

  test('받아쓰기는 가벼운 모델, 정리는 일반 모델(무료 한도를 모델별로 나눠 쓴다)', () {
    expect(transcriberModel, 'gemini-3.5-flash-lite');
    expect(geminiModel, 'gemini-3.8-flash');
    expect(transcribeModel, 'gemini-transcribe-1');
  });
}
