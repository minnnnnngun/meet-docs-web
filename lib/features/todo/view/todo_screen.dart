import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../meeting/meeting_actions.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../model/todo_entry.dart';

class TodoScreen extends ConsumerWidget {
  const TodoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todosAsync = ref.watch(todosProvider);

    final textTheme = Theme.of(context).textTheme;

    return WorkspaceScaffold(
      title: '할 일',
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(todosProvider),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: WorkspacePage(
            maxWidth: 960,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '할 일 모아보기',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '회의별 할 일을 확인하고 완료한 항목에 표시하세요.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: WorkspaceColors.muted,
                  ),
                ),
                const SizedBox(height: 28),
                todosAsync.when(
                  data: _buildList,
                  loading: () => const Padding(
                    padding: EdgeInsets.all(32),
                    child: LoadingView(),
                  ),
                  error: (error, _) => ErrorRetryView(
                    error: error,
                    onRetry: () => ref.invalidate(todosProvider),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildList(List<TodoEntry> todos) {
    final totalDone = todos.where((t) => t.checked).length;
    final totalPending = todos.length - totalDone;
    // 회의별로 묶는다(저장소가 최근 회의 순으로 정렬해 준다).
    final byMeeting = <String, List<TodoEntry>>{};
    for (final t in todos) {
      byMeeting.putIfAbsent(t.meetingId, () => []).add(t);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _SummaryChip(
              label: '할 일',
              count: totalPending,
              color: WorkspaceColors.primary,
              icon: Icons.check_box_outline_blank_rounded,
            ),
            _SummaryChip(
              label: '한 일',
              count: totalDone,
              color: WorkspaceColors.primaryDeep,
              icon: Icons.check_circle_outline_rounded,
            ),
          ],
        ),
        const SizedBox(height: 20),
        if (byMeeting.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: Column(
                children: [
                  Icon(
                    Icons.checklist_rounded,
                    size: 32,
                    color: WorkspaceColors.primary,
                  ),
                  SizedBox(height: 12),
                  Text('아직 정리된 할 일이 없어요', textAlign: TextAlign.center),
                ],
              ),
            ),
          )
        else
          for (final entries in byMeeting.values)
            _MeetingTodoCard(entries: entries),
      ],
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final IconData icon;
  const _SummaryChip({
    required this.label,
    required this.count,
    required this.color,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
          ),
        ],
      ),
    );
  }
}

class _MeetingTodoCard extends StatelessWidget {
  final List<TodoEntry> entries;
  const _MeetingTodoCard({required this.entries});

  @override
  Widget build(BuildContext context) {
    final first = entries.first;
    final d = first.meetingCreatedAt.toLocal();
    final dateStr =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    // 안 한 일을 위에, 한 일을 아래에.
    final sorted = [
      ...entries.where((e) => !e.checked),
      ...entries.where((e) => e.checked),
    ];

    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => context.push('/detail/${first.meetingId}'),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          first.meetingTitle.isEmpty
                              ? '제목 없음'
                              : first.meetingTitle,
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dateStr,
                          style: textTheme.bodySmall?.copyWith(
                            color: WorkspaceColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: WorkspaceColors.muted,
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1, color: WorkspaceColors.line),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Column(
              children: [
                for (final entry in sorted)
                  _ActionCheckRow(
                    key: ValueKey(
                      '${entry.agendaItemId}/${entry.index}/${entry.text}',
                    ),
                    entry: entry,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// 체크 가능한 할 일 행. Firestore 실시간 구독이 화면을 갱신한다.
class _ActionCheckRow extends ConsumerWidget {
  final TodoEntry entry;
  const _ActionCheckRow({super.key, required this.entry});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final checked = entry.checked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: checked,
            onChanged: (v) => setActionChecked(
              context,
              ref,
              entry.meetingId,
              entry.agendaItemId,
              entry.index,
              entry.text,
              v ?? false,
            ),
            semanticLabel: entry.text,
            activeColor: WorkspaceColors.primaryDeep,
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.text,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.4,
                      color: checked
                          ? WorkspaceColors.muted
                          : WorkspaceColors.ink,
                      decoration: checked ? TextDecoration.lineThrough : null,
                    ),
                  ),
                  if (entry.agenda.isNotEmpty)
                    Text(
                      entry.agenda,
                      style: const TextStyle(
                        fontSize: 11,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            onPressed: () => deleteActionItem(
              context,
              ref,
              entry.meetingId,
              entry.agendaItemId,
              entry.index,
              entry.text,
            ),
            icon: const Icon(Icons.close_rounded, size: 18),
            color: WorkspaceColors.muted,
            tooltip: '삭제',
          ),
        ],
      ),
    );
  }
}
