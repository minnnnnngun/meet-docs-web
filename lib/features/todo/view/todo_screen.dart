import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/todo_check.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/meeting_chip.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/motion.dart';
import '../../meeting/meeting_actions.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../model/todo_entry.dart';

/// 체크하고 이만큼 지난 할 일은 '지난 한 일'로 접어 둔다(지우지는 않는다).
const recentDoneFor = Duration(days: 7);

/// 끝낸 일을 최근 것과 지난 것으로 나눈다. 체크한 시각을 모르면(기록 전에 체크) 지난 것으로 본다.
({List<TodoEntry> recent, List<TodoEntry> old}) splitDone(
  Iterable<TodoEntry> done,
  DateTime now,
) {
  final recent = <TodoEntry>[];
  final old = <TodoEntry>[];
  for (final t in done) {
    final at = t.checkedAt;
    (at != null && now.difference(at) <= recentDoneFor ? recent : old).add(t);
  }
  return (recent: recent, old: old);
}

class TodoScreen extends ConsumerWidget {
  const TodoScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final todosAsync = ref.watch(todosProvider);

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
                  '할 일',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: WorkspaceColors.ink,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '회의에서 정해진 일을 확인하고, 끝낸 일에 표시하세요.',
                  style: TextStyle(fontSize: 15, color: WorkspaceColors.muted),
                ),
                const SizedBox(height: 32),
                todosAsync.when(
                  data: (todos) => _Body(todos: todos),
                  loading: () => const _Body(todos: null),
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
}

class _Body extends StatelessWidget {
  const _Body({required this.todos});

  /// null이면 불러오는 중.
  final List<TodoEntry>? todos;

  @override
  Widget build(BuildContext context) {
    final todos = this.todos;
    final loading = todos == null;
    final pending = [...?todos?.where((t) => !t.checked)];
    final done = [...?todos?.where((t) => t.checked)];
    final split = splitDone(done, DateTime.now());
    final meetings = {...?todos?.map((t) => t.meetingId)}.length;
    final stats = [
      ('남은 할 일', pending.length, WorkspaceColors.ink),
      ('한 일', done.length, WorkspaceColors.primary),
      ('회의', meetings, WorkspaceColors.ink),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          runSpacing: 16,
          children: [
            for (final (label, n, color) in stats)
              SizedBox(
                width: 190,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    loading
                        ? const SkeletonNumber()
                        : CountUp(
                            value: n,
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              color: color,
                            ),
                          ),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 36),
        if (loading)
          const SkeletonRows(count: 4)
        else if (todos.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              '아직 정리된 할 일이 없어요',
              textAlign: TextAlign.center,
              style: TextStyle(color: WorkspaceColors.muted),
            ),
          )
        else ...[
          _Section(title: '남은 할 일', entries: pending, removable: true),
          if (split.recent.isNotEmpty) ...[
            const SizedBox(height: 40),
            _Section(title: '최근 한 일', entries: split.recent, removable: false),
          ],
          if (split.old.isNotEmpty) ...[
            const SizedBox(height: 28),
            _OldDone(entries: split.old),
          ],
        ],
      ],
    );
  }
}

/// 체크한 지 7일이 지난 일. 기본으로 접혀 있다.
class _OldDone extends StatefulWidget {
  const _OldDone({required this.entries});

  final List<TodoEntry> entries;

  @override
  State<_OldDone> createState() => _OldDoneState();
}

class _OldDoneState extends State<_OldDone> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('old-done-toggle'),
            onPressed: () => setState(() => _open = !_open),
            icon: AnimatedRotation(
              turns: _open ? 0.25 : 0,
              duration: const Duration(milliseconds: 180),
              child: const Icon(Icons.chevron_right_rounded, size: 20),
            ),
            label: Text('지난 한 일 ${widget.entries.length}개'),
            style: TextButton.styleFrom(foregroundColor: WorkspaceColors.muted),
          ),
        ),
        if (_open) ...[
          Divider(height: 1, color: WorkspaceColors.line),
          for (final e in widget.entries)
            _TodoRow(
              key: ValueKey(
                'old/${e.meetingId}/${e.agendaItemId}/${e.index}/${e.text}',
              ),
              entry: e,
              removable: false,
            ),
        ],
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.entries,
    required this.removable,
  });

  final String title;
  final List<TodoEntry> entries;
  final bool removable;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
              color: WorkspaceColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Divider(height: 1, color: WorkspaceColors.line),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              '모두 끝냈어요.',
              style: TextStyle(color: WorkspaceColors.muted),
            ),
          ),
        for (final (i, e) in entries.indexed)
          FadeSlideIn(
            key: ValueKey(
              '${e.meetingId}/${e.agendaItemId}/${e.index}/${e.text}',
            ),
            index: i,
            child: _TodoRow(entry: e, removable: removable),
          ),
      ],
    );
  }
}

class _TodoRow extends ConsumerWidget {
  const _TodoRow({super.key, required this.entry, required this.removable});

  final TodoEntry entry;
  final bool removable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return CheckAndLeave(
      checked: entry.checked,
      onCommit: (v) => setActionChecked(
        context,
        ref,
        entry.meetingId,
        entry.agendaItemId,
        entry.index,
        entry.text,
        v,
      ),
      builder: (context, checked, onChanged) => Container(
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: WorkspaceColors.line)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CheckPop(
              checked: checked,
              child: Checkbox(
                value: checked,
                semanticLabel: entry.text,
                activeColor: WorkspaceColors.primary,
                onChanged: onChanged,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    StrikeText(
                      entry.text,
                      struck: checked,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                        color: WorkspaceColors.ink,
                      ),
                    ),
                    if (entry.agenda.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        entry.agenda,
                        style: TextStyle(
                          fontSize: 13,
                          color: WorkspaceColors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: InkWell(
                onTap: () => context.push('/detail/${entry.meetingId}'),
                borderRadius: BorderRadius.circular(6),
                child: MeetingChip(entry.meetingTitle),
              ),
            ),
            if (removable)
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
              )
            else
              const SizedBox(width: 48),
          ],
        ),
      ),
    );
  }
}
