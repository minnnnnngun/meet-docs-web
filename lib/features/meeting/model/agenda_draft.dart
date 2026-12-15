import 'meeting_model.dart';

final _bullet = RegExp(r'^\s*(?:[•·\-*]\s*)?');

/// 여러 줄 입력을 목록으로: 줄마다 한 항목, 빈 줄과 앞의 글머리 기호는 뗀다.
List<String> linesToList(String text) => text
    .split('\n')
    .map((l) => l.replaceFirst(_bullet, '').trim())
    .where((l) => l.isNotEmpty)
    .toList();

/// 회의록 수정 화면에서 안건 하나를 고치는 동안의 상태. 목록은 줄바꿈 글로 다룬다.
class AgendaDraft {
  AgendaDraft._({
    required this.id,
    required this.agenda,
    required this.content,
    required this.discussions,
    required this.speakerPoints,
    required this.completed,
    required this.actions,
    required this.decision,
    required this.checkedByText,
    this.checkedAtByText = const {},
  });

  factory AgendaDraft.fromItem(AgendaItem item) => AgendaDraft._(
    id: item.id,
    agenda: item.agenda,
    content: item.content ?? '',
    discussions: item.discussions.join('\n'),
    speakerPoints: item.speakerPoints.join('\n'),
    completed: item.completedItems.join('\n'),
    actions: item.actionItems.join('\n'),
    decision: item.decision ?? '',
    checkedByText: {
      for (var i = 0; i < item.actionItems.length; i++)
        item.actionItems[i]: item.isActionChecked(i),
    },
    checkedAtByText: {
      for (var i = 0; i < item.actionItems.length; i++)
        item.actionItems[i]:
            item.actionCheckedTime(i)?.millisecondsSinceEpoch ?? 0,
    },
  );

  factory AgendaDraft.empty() => AgendaDraft._(
    id: '',
    agenda: '',
    content: '',
    discussions: '',
    speakerPoints: '',
    completed: '',
    actions: '',
    decision: '',
    checkedByText: const {},
  );

  final String id;
  String agenda;
  String content;
  String discussions;
  String speakerPoints;
  String completed;
  String actions;
  String decision;

  /// 원래 할 일 글자 → 체크 여부. 수정 후에도 같은 글자면 체크를 이어받는다.
  final Map<String, bool> checkedByText;

  /// 원래 할 일 글자 → 체크한 시각(밀리초, 모르면 0).
  final Map<String, int> checkedAtByText;

  bool get isBlank => [
    agenda,
    content,
    discussions,
    speakerPoints,
    completed,
    actions,
    decision,
  ].every((t) => t.trim().isEmpty);

  /// 할 일 체크 상태는 글자가 같은 할 일에서 이어받는다(새로 쓴 할 일은 체크 해제).
  AgendaItem toItem(int order) {
    final actionItems = linesToList(actions);
    String? orNull(String t) => t.trim().isEmpty ? null : t.trim();
    return AgendaItem(
      id: id,
      agenda: agenda.trim(),
      order: order,
      content: orNull(content),
      discussions: linesToList(discussions),
      speakerPoints: linesToList(speakerPoints),
      decision: orNull(decision),
      completedItems: linesToList(completed),
      actionItems: actionItems,
      actionChecked: [for (final a in actionItems) checkedByText[a] ?? false],
      actionCheckedAt: [
        for (final a in actionItems)
          (checkedByText[a] ?? false) ? checkedAtByText[a] ?? 0 : 0,
      ],
    );
  }
}
