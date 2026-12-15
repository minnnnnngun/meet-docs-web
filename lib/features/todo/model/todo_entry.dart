/// 할 일 모아보기의 한 줄: 어느 회의, 어느 안건의 몇 번째 할 일인지.
class TodoEntry {
  final String meetingId;
  final String meetingTitle;
  final DateTime meetingCreatedAt;
  final String agendaItemId;
  final String agenda;
  final int index;
  final String text;
  final bool checked;

  /// 체크한 시각(체크 안 했거나 모르면 null).
  final DateTime? checkedAt;

  const TodoEntry({
    required this.meetingId,
    required this.meetingTitle,
    required this.meetingCreatedAt,
    required this.agendaItemId,
    required this.agenda,
    required this.index,
    required this.text,
    required this.checked,
    this.checkedAt,
  });
}
