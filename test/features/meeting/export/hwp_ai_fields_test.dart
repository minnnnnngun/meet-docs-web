// v11 (2026-12-21): 새 파일. "AI가 칸 이름에 맞게 작성" 칸 채우기 테스트.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/berserker_hwp.dart';
import 'package:meet_docs_web/features/meeting/export/hwp_ai_fields.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/json_writer.dart';
import 'package:meet_docs_web/features/template/model/hwp_form.dart';

class _Writer implements JsonWriter {
  _Writer(this.answer);
  final String answer;
  String? prompt;
  int calls = 0;

  @override
  Future<String> writeJson(String prompt) async {
    calls++;
    this.prompt = prompt;
    return answer;
  }
}

Meeting _meeting({Map<String, String> extra = const {}}) => Meeting(
  id: 'm',
  title: '정기 회의',
  status: MeetingStatus.completed,
  createdAt: DateTime(2026, 12, 21),
  hwpExtra: extra,
  agendaItems: [
    AgendaItem(
      agenda: '서버 이전',
      order: 0,
      content: '다음 주 클라우드로 옮긴다',
      decision: '1월 5일까지 완료',
    ),
  ],
);

const _kinds = {
  '일시': HwpFieldKind.date,
  '향후 계획': HwpFieldKind.ai,
  '건의 사항': HwpFieldKind.ai,
};

void main() {
  test('규칙으로 모르는 칸은 AI가 쓰는 칸으로 고른다', () {
    expect(guessHwpFieldKind('향후 계획'), HwpFieldKind.ai);
    expect(guessHwpFieldKind('일 시'), HwpFieldKind.date);
  });

  test('AI가 칸 이름에 맞게 쓴 글을 hwpExtra에 넣고, 받을 때 묻는 창에 미리 채운다', () async {
    final writer = _Writer(
      '```json\n[{"label": "향후계획", "text": "- 1월 5일까지 서버 이전"},'
      ' {"label": "건의 사항", "text": ""}, {"label": "모르는 칸", "text": "x"}]\n```',
    );
    final m = await withAiHwpFields(_meeting(), _kinds, writer);
    expect(writer.prompt, contains('1. 향후 계획'));
    expect(writer.prompt, contains('다음 주 클라우드로 옮긴다'));
    // 띄어쓰기가 달라도 양식의 칸 이름으로 맞추고, 빈 글·모르는 칸은 버린다.
    expect(m.hwpExtra, {'향후 계획': '- 1월 5일까지 서버 이전'});

    final asked = hwpAskFields(m, _kinds);
    final plan = asked.firstWhere((f) => f.label == '향후 계획');
    expect(plan.value, '- 1월 5일까지 서버 이전');
    expect(asked.any((f) => f.label == '건의 사항'), isTrue);
    expect(hwpFieldsFor(m, _kinds)['향후 계획'], '- 1월 5일까지 서버 이전');
  });

  test('이미 적어 둔 칸은 AI를 다시 부르지 않는다', () async {
    final writer = _Writer('[]');
    final m = _meeting(extra: {'향후 계획': '직접 쓴 글', '건의 사항': '없음'});
    expect(aiFieldsToWrite(m, _kinds), isEmpty);
    await withAiHwpFields(m, _kinds, writer);
    expect(writer.calls, 0);
  });

  test('AI 답이 JSON이 아니면 아무것도 넣지 않는다', () {
    expect(parseHwpFieldTexts('잘 모르겠어요', ['향후 계획']), isEmpty);
  });
}
