// v5 (2026-12-16): 새 파일. 앞부분·뒷부분 정리 결과 합치기 테스트.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/agenda_merge.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';

AgendaItem item(
  String agenda, {
  String? content,
  List<String> discussions = const [],
  String? decision,
  List<String> actions = const [],
}) => AgendaItem(
  agenda: agenda,
  order: 0,
  content: content,
  discussions: discussions,
  decision: decision,
  actionItems: actions,
);

void main() {
  test('같은 제목(띄어쓰기 달라도)은 하나로 합친다', () {
    final out = combineSameTitles([
      item('서버 도입', content: '앞', actions: ['견적']),
      item('일정'),
      item('서버  도입', content: '뒤', actions: ['견적', '구매']),
    ]);
    expect(out.map((i) => i.agenda), ['서버 도입', '일정']);
    expect(out.first.content, '앞 뒤');
    expect(out.first.actionItems, ['견적', '구매']);
    expect(out.first.actionChecked, [false, false]);
  });

  test('합친 논의 내용은 상한(5개) 안에서 뒷부분 몫을 2개까지 남긴다', () {
    final out = combineSameTitles([
      item('예산', discussions: ['a1', 'a2', 'a3', 'a4', 'a5']),
      item('예산', discussions: ['b1', 'b2', 'b3']),
    ]);
    expect(out.single.discussions, ['a1', 'a2', 'a3', 'b1', 'b2']);
  });

  test('기본 양식은 많이 논의된 안건부터, 알림 항목은 맨 뒤', () {
    final out = mergeAgendaParts(
      [
        item(berserkerNoticeTitle, discussions: ['x', 'y', 'z']),
        item('일정'),
      ],
      [
        item('서버', discussions: ['a'], decision: '구매'),
        item('일정', discussions: ['b']),
      ],
      const [],
    );
    expect(out.map((i) => i.agenda), ['서버', '일정', berserkerNoticeTitle]);
    expect(out.map((i) => i.order), [0, 1, 2]);
  });

  test('템플릿 제목이 있으면 그 순서대로, 맞지 않는 주제는 뒤에', () {
    final out = mergeAgendaParts(
      [item('기타 논의'), item('진행 상황')],
      [item('다음 계획'), item('진행 상황', content: '뒤')],
      const ['진행 상황', '다음 계획'],
    );
    expect(out.map((i) => i.agenda), ['진행 상황', '다음 계획', '기타 논의']);
    expect(out.first.content, '뒤');
  });
}
