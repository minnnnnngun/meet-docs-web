import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/home/dashboard.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';

Meeting _m(
  String id,
  String title,
  MeetingStatus status, {
  List<AgendaItem> items = const [],
  String? error,
  DateTime? at,
}) => Meeting(
  id: id,
  title: title,
  status: status,
  error: error,
  createdAt: at ?? DateTime(2026, 12, 14, 9),
  updatedAt: at ?? DateTime(2026, 12, 14, 9),
  agendaItems: items,
);

TodoEntry _t(String text, {bool checked = false}) => TodoEntry(
  meetingId: 'm',
  meetingTitle: '회의',
  meetingCreatedAt: DateTime(2026, 12, 14),
  agendaItemId: 'a',
  agenda: '안건',
  index: 0,
  text: text,
  checked: checked,
);

void main() {
  group('meetingSubtitle', () {
    test('완료면 안건 제목을 · 로 잇는다', () {
      final m = _m(
        '1',
        '회의',
        MeetingStatus.completed,
        items: [
          AgendaItem(agenda: '서버용 컴퓨터 확보', order: 0),
          AgendaItem(agenda: '안건 2', order: 1, content: '다음 방문 일정을 정했다.'),
        ],
      );
      expect(meetingSubtitle(m), '서버용 컴퓨터 확보 · 다음 방문 일정을 정했다');
    });

    test('실패면 오류 문구, 안건이 없으면 빈 문자열', () {
      expect(
        meetingSubtitle(
          _m('1', '회의', MeetingStatus.failed, error: '음성을 인식하지 못했어요.'),
        ),
        '음성을 인식하지 못했어요.',
      );
      expect(meetingSubtitle(_m('2', '회의', MeetingStatus.completed)), '');
    });
  });

  test('dashboardStats: 회의록 수, 남은/한 할 일, 실패 수', () {
    final stats = dashboardStats(
      [
        _m('1', 'a', MeetingStatus.completed),
        _m('2', 'b', MeetingStatus.failed),
        _m('3', 'c', MeetingStatus.failed),
      ],
      [_t('x'), _t('y'), _t('z', checked: true)],
    );
    expect(stats.meetings, 3);
    expect(stats.pending, 2);
    expect(stats.done, 1);
    expect(stats.failed, 2);
  });

  test('upcomingTodos: 안 한 일만, 기본 3개까지', () {
    final list = upcomingTodos([
      _t('done', checked: true),
      _t('a'),
      _t('b'),
      _t('c'),
      _t('d'),
    ]);
    expect(list.map((t) => t.text), ['a', 'b', 'c']);
    expect(upcomingTodos([_t('done', checked: true)]), isEmpty);
  });

  test('buildActivity: 완료·실패·할 일 생성을 최근 순으로', () {
    final events = buildActivity([
      _m(
        '1',
        '주간 회의',
        MeetingStatus.completed,
        at: DateTime(2026, 12, 14, 22),
        items: [
          AgendaItem(agenda: 'a', order: 0, actionItems: ['x', 'y']),
        ],
      ),
      _m('2', '녹음', MeetingStatus.failed, at: DateTime(2026, 12, 14, 19)),
      _m('3', '진행 중', MeetingStatus.analyzing, at: DateTime(2026, 12, 14, 23)),
    ]);
    expect(events.map((e) => (e.subject, e.message, e.failed)), [
      ('주간 회의', '회의록이 완성됐어요.', false),
      ('할 일 2개', '가 회의록에서 만들어졌어요.', false),
      ('녹음', '처리에 실패했어요.', true),
    ]);
  });

  test('statusCounts: 전체/완료/실패', () {
    final c = statusCounts([
      _m('1', 'a', MeetingStatus.completed),
      _m('2', 'b', MeetingStatus.failed),
      _m('3', 'c', MeetingStatus.transcribing),
    ]);
    expect((c.all, c.completed, c.failed), (3, 1, 1));
  });
}
