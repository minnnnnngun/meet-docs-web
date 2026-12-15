import '../model/meeting_minutes_layout.dart';
import '../model/meeting_model.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// "2026년 12월 15일 (화) 19:00"
String hwpDateTime(DateTime d) {
  final l = d.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${l.year}년 ${l.month}월 ${l.day}일 (${_weekdays[l.weekday - 1]}) '
      '${two(l.hour)}:${two(l.minute)}';
}

bool _isNotice(String title) {
  final t = title.replaceAll(RegExp(r'\s+'), '');
  return t == '기타' || t.contains('알림') || t.contains('공지');
}

/// 버서커 회의록 HWP 양식의 칸 이름 → 채울 내용.
/// 안건 제목이 '기타 / 알림'인 항목은 그 칸으로, 나머지는 안건 칸(제목 목록)과
/// 회의 내용 칸(안건별 정리)에 넣는다. 시설과의 협의사항 칸에는 안건 1~3을
/// 한 문장씩 정리해 넣는다. 한 일·할 일은 HWP에 적지 않는다.
Map<String, String> berserkerHwpFields(Meeting m) {
  final sorted = m.agendaItems.indexed.toList()
    ..sort((a, b) {
      final order = a.$2.order.compareTo(b.$2.order);
      return order == 0 ? a.$1.compareTo(b.$1) : order;
    });
  final topics = <AgendaItem>[];
  final notice = <AgendaItem>[];
  for (final (_, item) in sorted) {
    final title = cleanAgendaTitle(item.agenda);
    if (_isNotice(title)) {
      notice.add(item);
    } else {
      topics.add(item);
    }
  }

  final agenda = <String>[];
  final content = <String>[];
  final summary = <String>[];
  for (final (i, item) in topics.indexed) {
    final title = MeetingMinutesLayout.topicName(item);
    final name = title.isEmpty ? '안건 ${i + 1}' : title;
    final numbered = '${i + 1}. $name';
    agenda.add(numbered);
    if (content.isNotEmpty) content.add('');
    content
      ..add(numbered)
      ..addAll(_details(item));
    if (i < 3) {
      final sentence = _summary(item);
      if (sentence.isNotEmpty) summary.add('${i + 1}. $name: $sentence');
    }
  }

  return {
    '일시': hwpDateTime(m.createdAt),
    '참석자': m.participantList.join(', '),
    '안건': agenda.join('\n'),
    '회의내용': content.join('\n'),
    '시설과의협의사항': summary.join('\n'),
    '기타/알림': [for (final item in notice) ..._details(item)].join('\n'),
  };
}

String _line(String s) => s.replaceAll(RegExp(r'\s+'), ' ').trim();

List<String> _details(AgendaItem item) {
  final out = <String>[];
  void add(String prefix, String? text) {
    final t = _line(text ?? '');
    if (t.isNotEmpty) out.add('$prefix$t');
  }

  add('', item.content);
  for (final d in item.discussions) {
    add('- ', d);
  }
  for (final s in item.speakerPoints) {
    add('- ', s);
  }
  add('→ 결론: ', item.decision);
  return out;
}

/// 안건을 정리한 한 문장: 요약, 없으면 결론, 없으면 첫 논의 내용.
String _summary(AgendaItem item) => [
  item.content,
  item.decision,
  item.discussions.isEmpty ? null : item.discussions.first,
].map((t) => _line(t ?? '')).firstWhere((t) => t.isNotEmpty, orElse: () => '');
