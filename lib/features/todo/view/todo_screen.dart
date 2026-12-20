// v10 (2026-12-21): 할 일 검색(할 일·안건·회의 제목). 검색 중에는 묶음과 지난 한 일을 모두 펼친다.
// v7 (2026-12-16): 회의 묶음 제목 줄의 버튼을 오른쪽 끝에 붙이고, 묶음의 할 일을 한 번에 끝내는
//   '모두 완료'(되돌리기 가능)를 더했다. 펼침 상태는 사용자가 누르기 전까지 순서(최근 3개)를 따른다.
// v6 (2026-12-16): 남은 할 일을 회의별로 묶어 최근 회의부터 보여 준다. 묶음은 접고 펼 수 있고
//   (최근 3개 회의만 펼쳐 둠), 제목 옆에 남은 개수를 보여 준다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/search/text_search.dart';
import '../../../shared/widgets/todo_check.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/meeting_chip.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/motion.dart';
import '../../meeting/data/meeting_repository.dart';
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

/// 회의 하나의 할 일 묶음.
typedef TodoGroup = ({
  String meetingId,
  String title,
  DateTime createdAt,
  List<TodoEntry> entries,
});

/// 할 일을 회의별로 묶는다. 최근 회의부터, 회의 안에서는 원래 순서대로.
List<TodoGroup> groupByMeeting(Iterable<TodoEntry> entries) {
  final groups = <String, TodoGroup>{};
  for (final e in entries) {
    groups
        .putIfAbsent(
          e.meetingId,
          () => (
            meetingId: e.meetingId,
            title: e.meetingTitle,
            createdAt: e.meetingCreatedAt,
            entries: <TodoEntry>[],
          ),
        )
        .entries
        .add(e);
  }
  return groups.values.toList()
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

/// 처음에 펼쳐 둘 최근 회의 묶음 수.
const openTodoGroups = 3;

/// 할 일 내용·안건·회의 제목에서 찾는다. 띄어 쓴 단어는 모두 들어 있어야 한다.
List<TodoEntry> filterTodos(List<TodoEntry> todos, String query) {
  final words = searchWords(query);
  if (words.isEmpty) return todos;
  return [
    for (final t in todos)
      if (containsAllWords('${t.text}\n${t.agenda}\n${t.meetingTitle}', words))
        t,
  ];
}

class TodoScreen extends ConsumerStatefulWidget {
  const TodoScreen({super.key});

  @override
  ConsumerState<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends ConsumerState<TodoScreen> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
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
                const SizedBox(height: 24),
                TextField(
                  key: const ValueKey('todo-search'),
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search, size: 20),
                    hintText: '할 일, 안건, 회의 제목으로 검색',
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
                const SizedBox(height: 28),
                todosAsync.when(
                  data: (todos) => _Body(todos: todos, query: _query),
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
  const _Body({required this.todos, this.query = ''});

  /// null이면 불러오는 중.
  final List<TodoEntry>? todos;
  final String query;

  @override
  Widget build(BuildContext context) {
    final todos = this.todos;
    final loading = todos == null;
    final searching = searchWords(query).isNotEmpty;
    final found = todos == null ? null : filterTodos(todos, query);
    final pending = [...?found?.where((t) => !t.checked)];
    final done = [...?found?.where((t) => t.checked)];
    final split = splitDone(done, DateTime.now());
    final meetings = {...?todos?.map((t) => t.meetingId)}.length;
    // 위 숫자는 검색과 상관없이 전체를 센다.
    final stats = [
      (
        '남은 할 일',
        [...?todos?.where((t) => !t.checked)].length,
        WorkspaceColors.ink,
      ),
      (
        '한 일',
        [...?todos?.where((t) => t.checked)].length,
        WorkspaceColors.primary,
      ),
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
        else if (searching && found!.isEmpty)
          Padding(
            padding: const EdgeInsets.all(32),
            child: Text(
              '"${query.trim()}"에 맞는 할 일이 없어요',
              key: const ValueKey('todo-search-empty'),
              textAlign: TextAlign.center,
              style: TextStyle(color: WorkspaceColors.muted),
            ),
          )
        else ...[
          if (searching) ...[
            Text(
              '검색 결과: 남은 할 일 ${pending.length}개 · 한 일 ${done.length}개',
              key: const ValueKey('todo-search-count'),
              style: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
            ),
            const SizedBox(height: 16),
          ],
          _PendingByMeeting(entries: pending, openAll: searching),
          if (split.recent.isNotEmpty) ...[
            const SizedBox(height: 40),
            _Section(title: '최근 한 일', entries: split.recent, removable: false),
          ],
          if (split.old.isNotEmpty) ...[
            const SizedBox(height: 28),
            _OldDone(
              // 검색 중에는 펼친 채로 보여 준다(접혀 있으면 찾은 것이 안 보인다).
              key: ValueKey('old-done-$searching'),
              entries: split.old,
              initiallyOpen: searching,
            ),
          ],
        ],
      ],
    );
  }
}

/// 체크한 지 7일이 지난 일. 기본으로 접혀 있다.
class _OldDone extends StatefulWidget {
  const _OldDone({
    super.key,
    required this.entries,
    this.initiallyOpen = false,
  });

  final List<TodoEntry> entries;
  final bool initiallyOpen;

  @override
  State<_OldDone> createState() => _OldDoneState();
}

class _OldDoneState extends State<_OldDone> {
  late bool _open = widget.initiallyOpen;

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

/// 남은 할 일: 회의별 묶음.
class _PendingByMeeting extends StatelessWidget {
  const _PendingByMeeting({required this.entries, this.openAll = false});

  final List<TodoEntry> entries;

  /// 검색 중에는 모든 회의 묶음을 펼친다.
  final bool openAll;

  @override
  Widget build(BuildContext context) {
    final groups = groupByMeeting(entries);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            '남은 할 일',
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
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              '모두 끝냈어요.',
              style: TextStyle(color: WorkspaceColors.muted),
            ),
          ),
        for (final (i, g) in groups.indexed)
          _MeetingGroup(
            key: ValueKey('todo-group-${g.meetingId}'),
            group: g,
            initiallyOpen: openAll || i < openTodoGroups,
          ),
      ],
    );
  }
}

class _MeetingGroup extends StatefulWidget {
  const _MeetingGroup({
    super.key,
    required this.group,
    required this.initiallyOpen,
  });

  final TodoGroup group;
  final bool initiallyOpen;

  @override
  State<_MeetingGroup> createState() => _MeetingGroupState();
}

class _MeetingGroupState extends State<_MeetingGroup> {
  /// 사용자가 직접 접거나 편 상태(누르기 전엔 null — 목록 순서를 따른다).
  bool? _userOpen;
  bool _busy = false;

  bool get _open => _userOpen ?? widget.initiallyOpen;

  Future<void> _checkAll(BuildContext context, WidgetRef ref) async {
    final entries = [...widget.group.entries];
    final messenger = ScaffoldMessenger.of(context);
    // 다 체크하면 이 묶음이 목록에서 사라지므로, 되돌리기용 저장소를 미리 잡아 둔다.
    final repo = ref.read(meetingRepositoryProvider);
    setState(() => _busy = true);
    final done = await setTodosChecked(repo, entries, true);
    if (mounted) setState(() => _busy = false);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            done == entries.length
                ? '할 일 $done개를 완료했어요'
                : '할 일 ${entries.length}개 중 $done개만 완료했어요',
          ),
          action: done == 0
              ? null
              : SnackBarAction(
                  label: '되돌리기',
                  onPressed: () => setTodosChecked(repo, entries, false),
                ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group;
    final d = g.createdAt.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: ValueKey('todo-group-toggle-${g.meetingId}'),
          onTap: () => setState(() => _userOpen = !_open),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: _open ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: WorkspaceColors.muted,
                  ),
                ),
                const SizedBox(width: 6),
                // 제목·날짜·개수는 왼쪽에 붙이고, 남는 자리는 이 칸이 차지해 버튼을 오른쪽 끝으로 민다.
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          g.title.trim().isEmpty ? '제목 없는 회의' : g.title,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: WorkspaceColors.ink,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        '${d.month}월 ${d.day}일',
                        style: TextStyle(
                          fontSize: 13,
                          color: WorkspaceColors.muted,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: WorkspaceColors.primarySoft,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${g.entries.length}개 남음',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: WorkspaceColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Consumer(
                  builder: (context, ref, _) => TextButton.icon(
                    key: ValueKey('todo-group-check-all-${g.meetingId}'),
                    onPressed: _busy ? null : () => _checkAll(context, ref),
                    icon: _busy
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.done_all_rounded, size: 18),
                    label: const Text('모두 완료'),
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/detail/${g.meetingId}'),
                  child: const Text('회의록'),
                ),
              ],
            ),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, e) in g.entries.indexed)
                  FadeSlideIn(
                    key: ValueKey(
                      '${e.meetingId}/${e.agendaItemId}/${e.index}/${e.text}',
                    ),
                    index: i,
                    child: _TodoRow(
                      entry: e,
                      removable: true,
                      showMeeting: false,
                    ),
                  ),
              ],
            ),
          ),
        Divider(height: 1, color: WorkspaceColors.line),
      ],
    );
  }
}

/// 할 일 여러 개를 한 번에 체크(또는 해제)한다. 성공한 개수를 돌려준다.
Future<int> setTodosChecked(
  MeetingRepository repo,
  List<TodoEntry> entries,
  bool checked,
) async {
  var done = 0;
  // 같은 안건의 할 일은 한 문서를 고치므로 차례로 저장한다.
  for (final e in entries) {
    try {
      await repo.setActionChecked(
        e.meetingId,
        e.agendaItemId,
        e.index,
        checked,
        e.text,
      );
      done++;
    } catch (_) {}
  }
  return done;
}

class _TodoRow extends ConsumerWidget {
  const _TodoRow({
    super.key,
    required this.entry,
    required this.removable,
    this.showMeeting = true,
  });

  final TodoEntry entry;
  final bool removable;

  /// 회의 묶음 안에서는 회의 표시를 하지 않는다.
  final bool showMeeting;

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
            if (showMeeting) ...[
              const SizedBox(width: 12),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: InkWell(
                  onTap: () => context.push('/detail/${entry.meetingId}'),
                  borderRadius: BorderRadius.circular(6),
                  child: MeetingChip(entry.meetingTitle),
                ),
              ),
            ],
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
