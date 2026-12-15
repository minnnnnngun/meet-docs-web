import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_minutes_layout.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';
import 'package:meet_docs_web/features/todo/view/todo_screen.dart';

void main() {
  TodoEntry t(String text, DateTime? at) => TodoEntry(
    meetingId: 'm',
    meetingTitle: '회의',
    meetingCreatedAt: DateTime(2026, 12, 1),
    agendaItemId: 'a',
    agenda: '',
    index: 0,
    text: text,
    checked: true,
    checkedAt: at,
  );

  test('체크한 지 7일이 지났거나 시각을 모르는 일은 지난 한 일로 접는다', () {
    final now = DateTime(2026, 12, 15);
    final s = splitDone([
      t('어제', DateTime(2026, 12, 14)),
      t('7일 전', DateTime(2026, 12, 8)),
      t('8일 전', DateTime(2026, 12, 7)),
      t('모름', null),
    ], now);
    expect(s.recent.map((e) => e.text), ['어제', '7일 전']);
    expect(s.old.map((e) => e.text), ['8일 전', '모름']);
  });

  test('체크 시각은 체크된 할 일에만 있다', () {
    final item = AgendaItem(
      agenda: 'a',
      order: 0,
      actionItems: ['x', 'y'],
      actionChecked: [true, false],
      actionCheckedAt: [1765000000000, 1765000000000],
    );
    expect(item.actionCheckedTime(0), isNotNull);
    expect(item.actionCheckedTime(1), isNull);
  });

  test('회의록의 한 일은 안건마다가 아니라 맨 아래 한 칸에 모인다', () {
    final md = MeetingMinutesLayout([
      AgendaItem(agenda: '배포', order: 0, completedItems: ['서버 세팅']),
      AgendaItem(agenda: '디자인', order: 1, completedItems: ['색 정리']),
    ]).toMarkdown();
    expect('**한 일**'.allMatches(md), isEmpty);
    expect(md.trimRight(), endsWith('## 한 일\n\n- 서버 세팅\n- 색 정리'));
  });
}
