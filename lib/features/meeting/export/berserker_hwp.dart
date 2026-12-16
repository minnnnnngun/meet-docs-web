// v6 (2026-12-16): 버서커 회의록 양식으로 만든 회의는 HWP 맨 위 제목을 양식 글
//   ("앱 개발 동아리‘버서커’회의록") 그대로 둔다.
import '../../template/model/hwp_form.dart';
import '../../template/model/template_model.dart';
import '../model/meeting_minutes_layout.dart';
import '../model/meeting_model.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

const _hangulMarks = '가나다라마바사아자차카타파하';

/// 회의 내용 칸의 안건 번호: 가, 나, 다 … 하, 그다음은 가1, 나1 ….
String hangulMark(int index) {
  final mark = _hangulMarks[index % _hangulMarks.length];
  final round = index ~/ _hangulMarks.length;
  return round == 0 ? mark : '$mark$round';
}

/// "2026년 12월 15일 (화)" — HWP 일시 칸이 좁아 시·분은 적지 않는다.
String hwpDate(DateTime d) {
  final l = d.toLocal();
  return '${l.year}. ${l.month}. ${l.day}.(${_weekdays[l.weekday - 1]})';
}

/// HWP 양식 맨 위 제목 칸에 넣을 글: 회의 제목. null이면 양식 글을 그대로 둔다
/// (버서커 회의록 양식으로 만든 회의이거나 회의 제목이 비었을 때).
String? hwpTitle(Meeting m) {
  if (m.sectionTitles.contains(berserkerFormMarker)) return null;
  final t = _line(m.title);
  return t.isEmpty ? null : t;
}

bool _isNotice(String title) {
  final t = title.replaceAll(RegExp(r'\s+'), '');
  return t == '기타' || t.contains('알림') || t.contains('공지');
}

/// 회의에서 HWP 칸 종류마다 채울 글을 만든다.
/// 안건 제목이 '기타 / 알림'인 항목은 알림 칸으로, 나머지는 안건으로 본다.
/// 할 일·한 일은 HWP에 적지 않는다(할 일은 할 일 페이지에서만 본다).
Map<HwpFieldKind, String> hwpFieldValues(Meeting m) {
  final sorted = m.agendaItems.indexed.toList()
    ..sort((a, b) {
      final order = a.$2.order.compareTo(b.$2.order);
      return order == 0 ? a.$1.compareTo(b.$1) : order;
    });
  final topics = <AgendaItem>[];
  final notice = <AgendaItem>[];
  for (final (_, item) in sorted) {
    (_isNotice(cleanAgendaTitle(item.agenda)) ? notice : topics).add(item);
  }

  final agenda = <String>[];
  final content = <String>[];
  final summary = <String>[];
  final decisions = <String>[];
  for (final (i, item) in topics.indexed) {
    final title = MeetingMinutesLayout.topicName(item);
    final name = title.isEmpty ? '안건 ${i + 1}' : title;
    final numbered = '${i + 1}. $name';
    agenda.add(numbered);
    if (content.isNotEmpty) content.add('');
    content
      ..add('${hangulMark(i)}. $name')
      ..addAll(_details(item));
    if (i < 3) {
      final sentence = _summary(item);
      if (sentence.isNotEmpty) summary.add('${i + 1}. $name: $sentence');
    }
    final decision = _line(item.decision ?? '');
    if (decision.isNotEmpty) decisions.add('${i + 1}. $name: $decision');
  }

  return {
    HwpFieldKind.date: hwpDate(m.createdAt),
    HwpFieldKind.title: m.title.trim(),
    HwpFieldKind.participants: m.participantList.join(', '),
    HwpFieldKind.place: _line(m.place ?? ''),
    HwpFieldKind.host: _line(m.host ?? ''),
    HwpFieldKind.recorder: _line(m.recorder ?? ''),
    HwpFieldKind.agenda: agenda.join('\n'),
    HwpFieldKind.content: content.join('\n'),
    HwpFieldKind.summary: summary.join('\n'),
    HwpFieldKind.decisions: decisions.join('\n'),
    HwpFieldKind.notice: [
      for (final item in notice) ..._details(item),
    ].join('\n'),
  };
}

/// 양식 칸 이름 → 채울 글. [kinds]는 칸 이름 → 칸 종류.
/// 앱이 채울 내용이 없는 칸은 사용자가 적어 둔 글([Meeting.hwpExtra])을 쓴다.
Map<String, String> hwpFieldsFor(Meeting m, Map<String, HwpFieldKind> kinds) {
  final values = hwpFieldValues(m);
  return {
    for (final MapEntry(:key, :value) in kinds.entries)
      if (_valueOf(m, values, key, value) case final v when v.isNotEmpty)
        key: v,
  };
}

String _valueOf(
  Meeting m,
  Map<HwpFieldKind, String> values,
  String label,
  HwpFieldKind kind,
) {
  final auto = kind == HwpFieldKind.none ? '' : values[kind] ?? '';
  return auto.isNotEmpty ? auto : (m.hwpExtra[label] ?? '').trim();
}

/// HWP로 받을 때 사용자에게 물을 칸: 장소·진행자·기록자·참석자, 그리고
/// 앱이 채울 내용이 없는 칸(비워 두기로 둔 칸 포함). 지금 값을 미리 채운다.
List<({String label, HwpFieldKind kind, String value})> hwpAskFields(
  Meeting m,
  Map<String, HwpFieldKind> kinds,
) {
  final values = hwpFieldValues(m);
  return [
    for (final MapEntry(:key, :value) in kinds.entries)
      if (askedHwpFieldKinds.contains(value) ||
          (value == HwpFieldKind.none ? '' : values[value] ?? '').isEmpty)
        (label: key, kind: value, value: _valueOf(m, values, key, value)),
  ];
}

/// 사용자가 적은 칸 글([answers], 칸 이름 → 글)을 회의에 반영한다.
/// 장소·진행자·기록자·참석자는 회의 항목에, 나머지는 [Meeting.hwpExtra]에.
Meeting applyHwpAnswers(
  Meeting m,
  Map<String, HwpFieldKind> kinds,
  Map<String, String> answers,
) {
  String? pick(HwpFieldKind kind) {
    for (final e in answers.entries) {
      if (kinds[e.key] == kind) return e.value.trim();
    }
    return null;
  }

  return m.copyWith(
    place: pick(HwpFieldKind.place),
    host: pick(HwpFieldKind.host),
    recorder: pick(HwpFieldKind.recorder),
    participants: pick(
      HwpFieldKind.participants,
    )?.split(',').map((p) => p.trim()).where((p) => p.isNotEmpty).join(', '),
    hwpExtra: {
      ...m.hwpExtra,
      for (final e in answers.entries)
        if (!askedHwpFieldKinds.contains(kinds[e.key])) e.key: e.value.trim(),
    },
  );
}

/// 내장 버서커 회의록 양식에 채울 글.
Map<String, String> berserkerHwpFields(Meeting m) =>
    hwpFieldsFor(m, berserkerHwpFieldKinds);

/// "회의 진행자: 발언"처럼 앞에 붙은 말한 사람 표시를 뗀다(HWP 회의록에는 적지 않는다).
/// "11:59"처럼 콜론 뒤가 숫자면 시간으로 보고 그대로 둔다.
String stripSpeakerLabel(String s) =>
    s.trim().replaceFirst(RegExp(r'^[^:：\n]{1,20}[:：](?!\d)\s*'), '');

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
    add('- ', stripSpeakerLabel(s));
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
