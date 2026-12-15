import 'meeting_model.dart';

typedef MinutesSection = ({
  String heading,
  String title,
  List<AgendaItem> items,
});

class MeetingMinutesLayout {
  final List<MinutesSection> sections;
  final List<AgendaItem> other;

  MeetingMinutesLayout._(List<MinutesSection> sections, List<AgendaItem> other)
    : sections = List.unmodifiable(sections),
      other = List.unmodifiable(other);

  factory MeetingMinutesLayout(
    List<AgendaItem> items, {
    List<String> sectionTitles = const [],
  }) {
    final sorted = items.indexed.toList()
      ..sort((a, b) {
        final order = a.$2.order.compareTo(b.$2.order);
        return order == 0 ? a.$1.compareTo(b.$1) : order;
      });
    final titles = <String, String>{};
    for (final rawTitle in sectionTitles) {
      final title = _normalizedName(rawTitle);
      if (title.isEmpty ||
          title == '기타' ||
          title == '회의 안건' ||
          title.startsWith('@양식:')) {
        continue;
      }
      titles.putIfAbsent(title.toLowerCase(), () => title);
    }
    final other = <AgendaItem>[];
    if (titles.isNotEmpty) {
      final groups = {for (final key in titles.keys) key: <AgendaItem>[]};
      for (final (_, item) in sorted) {
        (groups[_groupKey(item)] ?? other).add(item);
      }
      return MeetingMinutesLayout._([
        for (final entry in titles.entries)
          (
            heading: entry.value,
            title: entry.value,
            items: List.unmodifiable(groups[entry.key]!),
          ),
      ], other);
    }

    final agenda = <AgendaItem>[];
    for (final (_, item) in sorted) {
      if (agenda.length < 3 && topicName(item).isNotEmpty) {
        agenda.add(item);
      } else {
        other.add(item);
      }
    }
    return MeetingMinutesLayout._([
      for (var index = 0; index < 3; index += 1)
        (
          heading: '안건 ${index + 1}',
          title: index < agenda.length
              ? topicName(agenda[index])
              : '안건 ${index + 1}',
          items: index < agenda.length ? [agenda[index]] : const [],
        ),
    ], other);
  }

  static String _normalizedName(String value) =>
      value.replaceAll(_whitespace, ' ').trim();

  /// 화면·파일에 보일 안건 이름(번호뿐인 제목은 내용으로 채운다). "기타"면 빈 문자열.
  static String topicName(AgendaItem item) {
    final name = _normalizedName(agendaTitleOf(item));
    return name == '기타' ? '' : name;
  }

  /// 맞춤 양식의 칸을 찾을 때는 AI가 준 제목을 그대로 비교한다.
  static String _groupKey(AgendaItem item) =>
      _normalizedName(cleanAgendaTitle(item.agenda)).toLowerCase();

  String numberedTitle(int index) => '${index + 1}. ${sections[index].title}';

  /// 모든 안건의 '한 일'을 한곳에 모은 것(안건마다 붙이지 않는다).
  List<String> get completed => [
    for (final section in sections)
      for (final item in section.items) ...item.completedItems,
    for (final item in other) ...item.completedItems,
  ].where((c) => c.trim().isNotEmpty).toList();

  String toMarkdown() {
    final blocks = [
      '## 회의 안건',
      [
        for (final (index, section) in sections.indexed)
          '${index + 1}. ${_escape(section.title)}',
      ].join('\n'),
    ];

    for (final section in sections) {
      blocks.addAll(['---', '## ${_escape(section.heading)}']);
      for (final item in section.items) {
        _appendDiscussion(blocks, item);
      }
      blocks.add('### 결론');
      for (final item in section.items) {
        _appendText(blocks, item.decision);
      }
    }

    blocks.addAll(['---', '## 기타']);
    for (final item in other) {
      final title = topicName(item);
      if (title.isNotEmpty) blocks.add('**${_escape(title)}**');
      _appendDiscussion(blocks, item);
      _appendText(blocks, item.decision, label: '결론');
    }

    final done = completed;
    if (done.isNotEmpty) {
      blocks.addAll([
        '---',
        '## 한 일',
        [for (final c in done) '- ${_escape(c)}'].join('\n'),
      ]);
    }
    return '${blocks.join('\n\n')}\n';
  }

  static void _appendDiscussion(List<String> blocks, AgendaItem item) {
    _appendText(blocks, item.content);
    _appendList(blocks, '주요 의견', item.discussions);
    _appendList(blocks, '발언자별 정리', item.speakerPoints);
    _appendList(blocks, '할 일', item.actionItems, checked: item.isActionChecked);
  }

  static void _appendText(List<String> blocks, String? value, {String? label}) {
    if (value == null || value.trim().isEmpty) return;
    if (label != null) blocks.add('**$label**');
    blocks.add(_escape(value));
  }

  static void _appendList(
    List<String> blocks,
    String label,
    List<String> values, {
    bool Function(int)? checked,
  }) {
    final entries = [
      for (final (index, value) in values.indexed)
        if (value.trim().isNotEmpty)
          '- ${checked == null ? '' : (checked(index) ? '[x] ' : '[ ] ')}'
              '${_escape(value)}',
    ];
    if (entries.isEmpty) return;
    blocks.addAll(['**$label**', entries.join('\n')]);
  }

  static final _whitespace = RegExp(r'\s+');
  static final _punctuationOnly = RegExp(
    r'''^[ !"#$%&'()*+,\-./:;<=>?@\[\]\\^_`{|}~]+$''',
  );
  static final _nonSpace = RegExp(r'[^ ]');
  static final _markdownControls = RegExp(r'[\\`*_#\[\]<>|~]');
  static final _lineMarker = RegExp(r'^(?:[-+]|\d+[.)])(?=\s)');

  static String _escape(String value) {
    final text = value.replaceAll(_whitespace, ' ').trim();
    if (_punctuationOnly.hasMatch(text)) {
      return text.replaceAllMapped(_nonSpace, (match) => '\\${match[0]}');
    }
    return text
        .replaceAllMapped(_markdownControls, (match) => '\\${match[0]}')
        .replaceFirstMapped(_lineMarker, (match) {
          final marker = match[0]!;
          final last = marker.length - 1;
          return '${marker.substring(0, last)}\\${marker[last]}';
        });
  }
}
