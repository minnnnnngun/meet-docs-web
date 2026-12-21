// v12 (2026-12-21): 새 파일. AI가 HWP 칸 이름을 읽고 채울 내용을 고르는 테스트.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/json_writer.dart';
import 'package:meet_docs_web/features/template/model/hwp_form.dart';
import 'package:meet_docs_web/features/template/model/hwp_kind_ai.dart';

class _Writer implements JsonWriter {
  _Writer(this.answer);
  final String answer;
  String? prompt;

  @override
  Future<String> writeJson(String prompt) async {
    this.prompt = prompt;
    return answer;
  }
}

void main() {
  test('AI가 고른 칸 종류를 쓰고, 답이 없거나 모르는 코드면 규칙 값을 쓴다', () async {
    final guessed = {
      '회의 일자': HwpFieldKind.ai, // 규칙으로는 못 알아봄
      '참여 인원': HwpFieldKind.ai,
      '서명': HwpFieldKind.ai,
      '안 건': HwpFieldKind.agenda,
    };
    final writer = _Writer(
      '[{"label": "회의일자", "text": "date"},'
      ' {"label": "참여 인원", "text": "participants"},'
      ' {"label": "서명", "text": "none"},'
      ' {"label": "안 건", "text": "모르는코드"}]',
    );
    final picked = await classifyHwpFields(guessed, writer);
    expect(picked, {
      '회의 일자': HwpFieldKind.date,
      '참여 인원': HwpFieldKind.participants,
      '서명': HwpFieldKind.none,
      '안 건': HwpFieldKind.agenda,
    });
    expect(writer.prompt, contains('1. 회의 일자'));
    expect(writer.prompt, contains('- ai:'));
  });

  test('AI 답을 읽지 못하면 규칙으로 고른 값 그대로', () async {
    final guessed = {'일 시': HwpFieldKind.date};
    expect(await classifyHwpFields(guessed, _Writer('모르겠어요')), guessed);
  });
}
