// v10 (2026-12-21): 정리된 안건(제목·요약·논의·결론)에서도 찾고, 어디서 찾았는지 보여 줄 글을 고른다.
import '../../shared/search/text_search.dart';
import '../meeting/model/meeting_model.dart';

/// 검색 대상: 제목·참석자·날짜·안건(제목·요약·논의·결론)·원문.
/// 띄어 쓴 단어는 모두 들어 있어야 하고, 영문은 대소문자를 가리지 않는다.
List<Meeting> filterMeetings(List<Meeting> meetings, String query) {
  final words = searchWords(query);
  if (words.isEmpty) return meetings;
  return [
    for (final m in meetings)
      if (containsAllWords(_haystack(m), words)) m,
  ];
}

String _haystack(Meeting m) => [
  m.title,
  m.participants ?? '',
  m.formattedDate,
  for (final it in m.agendaItems) ..._agendaTexts(it),
  m.rawText ?? '',
].join('\n');

List<String> _agendaTexts(AgendaItem it) => [
  it.agenda,
  it.content ?? '',
  ...it.discussions,
  it.decision ?? '',
];

/// 제목 말고 어디서 찾았는지: (어디, 앞뒤 글). 제목에서 다 찾았으면 null.
({String where, String text})? meetingMatch(Meeting m, String query) {
  final words = searchWords(query);
  if (words.isEmpty || containsAllWords(m.title, words)) return null;
  for (final it in m.agendaItems) {
    for (final t in _agendaTexts(it)) {
      final s = searchSnippet(t, words);
      if (s != null) return (where: '안건 · ${it.agenda}', text: s);
    }
  }
  final p = searchSnippet(m.participants ?? '', words);
  if (p != null) return (where: '참석자', text: p);
  final r = searchSnippet(m.rawText ?? '', words);
  if (r != null) return (where: '원문', text: r);
  return null;
}
