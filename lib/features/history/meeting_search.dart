import '../meeting/model/meeting_model.dart';

/// 제목·참석자·날짜·원문에서 검색한다. 띄어 쓴 단어는 모두 들어 있어야 하고,
/// 영문은 대소문자를 가리지 않는다.
List<Meeting> filterMeetings(List<Meeting> meetings, String query) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  if (words.isEmpty) return meetings;
  return [
    for (final m in meetings)
      if (() {
        final haystack = [
          m.title,
          m.participants ?? '',
          m.formattedDate,
          m.rawText ?? '',
        ].join('\n').toLowerCase();
        return words.every(haystack.contains);
      }())
        m,
  ];
}
