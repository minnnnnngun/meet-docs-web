import 'package:flutter/material.dart';

import '../../../core/theme/workspace_theme.dart';
import '../model/meeting_minutes_layout.dart';
import '../model/meeting_model.dart';

class FixedMeetingMinutes extends StatelessWidget {
  const FixedMeetingMinutes({
    super.key,
    required this.items,
    this.sectionTitles = const [],
  });

  final List<AgendaItem> items;
  final List<String> sectionTitles;

  @override
  Widget build(BuildContext context) {
    final minutes = MeetingMinutesLayout(items, sectionTitles: sectionTitles);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _MinutesSection(
          title: '회의 안건',
          children: [
            for (var i = 0; i < minutes.sections.length; i++)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(minutes.numberedTitle(i)),
              ),
          ],
        ),
        for (final section in minutes.sections)
          _MinutesSection(
            title: section.heading,
            children: [
              for (final item in section.items) ..._discussion(item),
              _Conclusion(texts: section.items.map((item) => item.decision)),
            ],
          ),
        _MinutesSection(
          title: '기타',
          children: [
            for (final (index, item) in minutes.other.indexed) ...[
              if (index > 0)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Divider(),
                ),
              if (MeetingMinutesLayout.topicName(item).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    MeetingMinutesLayout.topicName(item),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ..._discussion(item),
              if (item.decision?.trim().isNotEmpty ?? false)
                _Conclusion(texts: [item.decision]),
            ],
          ],
        ),
      ],
    );
  }

  List<Widget> _discussion(AgendaItem item) => [
    if (item.content?.trim().isNotEmpty ?? false)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Text(item.content!, style: const TextStyle(height: 1.5)),
      ),
    if (item.discussions.isNotEmpty)
      _MinutesList(label: '주요 의견', items: item.discussions),
    if (item.speakerPoints.isNotEmpty)
      _MinutesList(label: '발언자별 정리', items: item.speakerPoints),
  ];
}

class _MinutesSection extends StatelessWidget {
  const _MinutesSection({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

class _Conclusion extends StatelessWidget {
  const _Conclusion({required this.texts});

  final Iterable<String?> texts;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '결론',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: WorkspaceColors.primary,
            ),
          ),
          for (final text in texts.whereType<String>())
            if (text.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(text, style: const TextStyle(height: 1.5)),
            ],
        ],
      ),
    );
  }
}

class _MinutesList extends StatelessWidget {
  const _MinutesList({required this.label, required this.items});

  final String label;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (label.isNotEmpty)
            Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
          for (final item in items)
            if (item.trim().isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text('• $item', style: TextStyle(height: 1.4)),
              ),
        ],
      ),
    );
  }
}
