// v10 (2026-12-21): 검색이 안건·결론까지 찾고, 찾은 곳(안건·참석자·원문)과 앞뒤 글을 강조해 보여 준다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/motion.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../home/dashboard.dart';
import '../../meeting/meeting_actions.dart';
import '../../meeting/model/meeting_model.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../meeting_search.dart';
import '../../../shared/search/text_search.dart';

enum _Filter { all, completed, failed }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  String _query = '';
  _Filter _filter = _Filter.all;

  List<Meeting> _apply(List<Meeting> meetings) {
    final byStatus = switch (_filter) {
      _Filter.all => meetings,
      _Filter.completed =>
        meetings.where((m) => m.status == MeetingStatus.completed).toList(),
      _Filter.failed =>
        meetings.where((m) => m.status == MeetingStatus.failed).toList(),
    };
    return filterMeetings(byStatus, _query);
  }

  @override
  Widget build(BuildContext context) {
    final meetingsAsync = ref.watch(meetingsWithAgendaProvider);
    final counts = statusCounts(meetingsAsync.valueOrNull ?? const []);
    final known = meetingsAsync.hasValue;

    return WorkspaceScaffold(
      title: '회의록 기록',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 1100,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '회의록 기록',
                          style: TextStyle(
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: WorkspaceColors.ink,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '지난 회의의 안건과 결론을 찾아보세요.',
                          style: TextStyle(
                            fontSize: 15,
                            color: WorkspaceColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: () => context.go('/'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                    ),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('새 회의록'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              TextField(
                key: const ValueKey('meeting-search'),
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.search, size: 20),
                  hintText: '제목, 참석자, 날짜, 안건, 결론, 원문으로 검색',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: WorkspaceColors.line),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: WorkspaceColors.line),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(999),
                    borderSide: BorderSide(color: WorkspaceColors.ink),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (f, label, n) in [
                    (_Filter.all, '전체', counts.all),
                    (_Filter.completed, '완료', counts.completed),
                    (_Filter.failed, '실패', counts.failed),
                  ])
                    _FilterChip(
                      label: known ? '$label $n' : label,
                      selected: _filter == f,
                      onTap: () => setState(() => _filter = f),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              meetingsAsync.when(
                data: (meetings) => meetings.isEmpty
                    ? _Empty(onCreate: () => context.go('/'))
                    : _Table(meetings: _apply(meetings), query: _query),
                loading: () => const SkeletonRows(count: 5, leading: 40),
                error: (error, _) => ErrorRetryView(
                  error: error,
                  onRetry: () => ref.invalidate(meetingsWithAgendaProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? WorkspaceColors.strong : WorkspaceColors.surface,
        shape: StadiumBorder(
          side: BorderSide(
            color: selected ? WorkspaceColors.strong : WorkspaceColors.line,
          ),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: selected
                    ? WorkspaceColors.onStrong
                    : WorkspaceColors.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          Text(
            '아직 회의록이 없어요',
            style: TextStyle(fontSize: 17, color: WorkspaceColors.ink),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('파일로 회의록 만들기'),
          ),
        ],
      ),
    );
  }
}

class _Table extends StatelessWidget {
  const _Table({required this.meetings, this.query = ''});

  final List<Meeting> meetings;
  final String query;

  @override
  Widget build(BuildContext context) {
    if (meetings.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          '검색 결과가 없습니다.',
          textAlign: TextAlign.center,
          style: TextStyle(color: WorkspaceColors.muted),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, bounds) {
        final wide = bounds.maxWidth >= 720;
        final header = TextStyle(fontSize: 13.5, color: WorkspaceColors.muted);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(child: Text('제목', style: header)),
                    SizedBox(width: 190, child: Text('날짜', style: header)),
                    SizedBox(width: 200, child: Text('상태', style: header)),
                  ],
                ),
              ),
            Divider(height: 1, color: WorkspaceColors.line),
            for (final (i, m) in meetings.indexed)
              FadeSlideIn(
                key: ValueKey(m.id),
                index: i,
                child: _Row(meeting: m, wide: wide, query: query),
              ),
          ],
        );
      },
    );
  }
}

class _Row extends ConsumerWidget {
  const _Row({required this.meeting, required this.wide, this.query = ''});

  final Meeting meeting;
  final bool wide;
  final String query;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subtitle = meetingSubtitle(meeting);
    final words = searchWords(query);
    final match = meetingMatch(meeting, query);
    final actions = [
      IconButton(
        onPressed: () => renameMeeting(context, ref, meeting.id, meeting.title),
        icon: const Icon(Icons.edit_outlined, size: 19),
        color: WorkspaceColors.ink,
        tooltip: '이름 변경',
      ),
      IconButton(
        onPressed: () =>
            confirmDeleteMeeting(context, ref, meeting.id, meeting.title),
        icon: const Icon(Icons.delete_outline, size: 20),
        color: WorkspaceColors.ink,
        tooltip: '삭제',
      ),
    ];
    final title = Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: WorkspaceColors.soft,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            Icons.description_outlined,
            size: 19,
            color: WorkspaceColors.muted,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              HighlightText(
                meeting.title,
                words: words,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: WorkspaceColors.ink,
                ),
                highlight: TextStyle(color: WorkspaceColors.primary),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
                ),
              ],
              if (match != null) ...[
                const SizedBox(height: 6),
                Text.rich(
                  key: const ValueKey('meeting-search-match'),
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '${match.where}  ',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: WorkspaceColors.primary,
                        ),
                      ),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.baseline,
                        baseline: TextBaseline.alphabetic,
                        child: HighlightText(
                          match.text,
                          words: words,
                          maxLines: 2,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: WorkspaceColors.muted,
                          ),
                          highlight: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: WorkspaceColors.ink,
                            backgroundColor: WorkspaceColors.primarySoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (!wide) ...[
                const SizedBox(height: 4),
                Text(
                  meeting.formattedDate,
                  style: TextStyle(fontSize: 13, color: WorkspaceColors.muted),
                ),
              ],
            ],
          ),
        ),
      ],
    );
    return InkWell(
      onTap: () => context.push(
        meeting.status == MeetingStatus.completed
            ? '/detail/${meeting.id}'
            : '/result/${meeting.id}',
      ),
      child: Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: WorkspaceColors.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            Expanded(child: title),
            if (wide)
              SizedBox(
                width: 190,
                child: Text(
                  meeting.formattedDate,
                  style: TextStyle(fontSize: 14.5, color: WorkspaceColors.ink),
                ),
              ),
            SizedBox(
              width: wide ? 100 : null,
              child: Align(
                alignment: Alignment.centerLeft,
                child: MeetingStatusBadge(meeting, fontSize: 12),
              ),
            ),
            ...actions,
          ],
        ),
      ),
    );
  }
}
