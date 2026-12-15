import '../meeting/model/meeting_model.dart';
import '../todo/model/todo_entry.dart';

/// 목록에서 제목 아래 한 줄: 완료면 안건 제목들, 실패면 오류 문구.
String meetingSubtitle(Meeting m) {
  if (m.status == MeetingStatus.failed) return m.error?.trim() ?? '';
  return m.agendaItems
      .map(agendaTitleOf)
      .where((t) => t.isNotEmpty && t != '기타')
      .join(' · ');
}

typedef DashboardStats = ({int meetings, int pending, int done, int failed});

DashboardStats dashboardStats(List<Meeting> meetings, List<TodoEntry> todos) {
  final done = todos.where((t) => t.checked).length;
  return (
    meetings: meetings.length,
    pending: todos.length - done,
    done: done,
    failed: meetings.where((m) => m.status == MeetingStatus.failed).length,
  );
}

/// 홈의 "다가오는 할 일": 안 한 일 먼저, 그다음 한 일.
/// 홈에 보일 할 일: 아직 안 한 일만, [limit]개까지(나머지는 할 일 화면에서 본다).
List<TodoEntry> upcomingTodos(List<TodoEntry> todos, {int limit = 3}) =>
    todos.where((t) => !t.checked).take(limit).toList();

typedef ActivityEvent = ({
  String subject,
  String message,
  DateTime at,
  bool failed,
});

/// 회의 상태에서 만든 활동 기록(최근 순). 진행 중인 회의는 넣지 않는다.
List<ActivityEvent> buildActivity(List<Meeting> meetings, {int limit = 8}) {
  final events = <ActivityEvent>[];
  for (final m in meetings) {
    final at = m.updatedAt ?? m.createdAt;
    if (m.status == MeetingStatus.completed) {
      events.add((
        subject: m.title,
        message: '회의록이 완성됐어요.',
        at: at,
        failed: false,
      ));
      final todos = m.agendaItems.fold<int>(
        0,
        (n, i) => n + i.actionItems.length,
      );
      if (todos > 0) {
        events.add((
          subject: '할 일 $todos개',
          message: '가 회의록에서 만들어졌어요.',
          at: at,
          failed: false,
        ));
      }
    } else if (m.status == MeetingStatus.failed) {
      events.add((
        subject: m.title,
        message: '처리에 실패했어요.',
        at: at,
        failed: true,
      ));
    }
  }
  // 같은 시각이면 넣은 순서를 지킨다(sort는 안정 정렬).
  events.sort((a, b) => b.at.compareTo(a.at));
  return events.take(limit).toList();
}

typedef StatusCounts = ({int all, int completed, int failed});

StatusCounts statusCounts(List<Meeting> meetings) => (
  all: meetings.length,
  completed: meetings.where((m) => m.status == MeetingStatus.completed).length,
  failed: meetings.where((m) => m.status == MeetingStatus.failed).length,
);
