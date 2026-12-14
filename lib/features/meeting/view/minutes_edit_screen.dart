import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/sidebar.dart';
import '../model/agenda_draft.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';

/// AI가 정리한 회의록(안건별 내용)을 사람이 직접 고치는 화면.
class MinutesEditScreen extends ConsumerStatefulWidget {
  const MinutesEditScreen({super.key, required this.meetingId});

  final String meetingId;

  @override
  ConsumerState<MinutesEditScreen> createState() => _MinutesEditScreenState();
}

class _MinutesEditScreenState extends ConsumerState<MinutesEditScreen> {
  List<AgendaDraft>? _drafts;
  bool _dirty = false;
  bool _saving = false;

  String get _detailPath => '/detail/${widget.meetingId}';

  void _changed() {
    if (!_dirty) setState(() => _dirty = true);
  }

  Future<void> _leave() async {
    if (_dirty) {
      final ok = await showConfirmModal(
        context,
        title: '수정을 그만둘까요?',
        message: '저장하지 않은 내용은 사라집니다.',
        confirmLabel: '나가기',
      );
      if (!ok || !mounted) return;
    }
    context.go(_detailPath);
  }

  Future<void> _save() async {
    final drafts = _drafts!.where((d) => !d.isBlank).toList();
    if (drafts.any((d) => d.agenda.trim().isEmpty)) {
      _snack('제목이 빈 안건이 있습니다.');
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(meetingRepositoryProvider).updateAgenda(widget.meetingId, [
        for (final (i, d) in drafts.indexed) d.toItem(i),
      ]);
      if (!mounted) return;
      _snack('회의록을 저장했습니다.');
      context.go(_detailPath);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack('저장 실패: ${friendlyError(e)}');
      }
    }
  }

  void _snack(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final meetingAsync = ref.watch(meetingDetailProvider(widget.meetingId));
    return WorkspaceScaffold(
      title: '회의록 수정',
      body: meetingAsync.when(
        data: (meeting) {
          // 처음 받은 내용으로만 시작한다(고치는 중에 덮어쓰지 않는다).
          _drafts ??= meeting.agendaItems.map(AgendaDraft.fromItem).toList();
          return _body(meeting);
        },
        loading: () => const DetailSkeleton(),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () =>
              ref.invalidate(meetingDetailProvider(widget.meetingId)),
        ),
      ),
    );
  }

  Widget _body(Meeting meeting) {
    final drafts = _drafts!;
    final textTheme = Theme.of(context).textTheme;
    return SingleChildScrollView(
      child: WorkspacePage(
        maxWidth: 940,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _saving ? null : _leave,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('돌아가기'),
              ),
            ),
            const SizedBox(height: 12),
            Text(meeting.title, style: textTheme.headlineMedium),
            const SizedBox(height: 8),
            Text(
              meeting.sectionTitles.isEmpty
                  ? '목록 칸은 한 줄에 한 항목씩 적습니다. 앞의 세 안건이 회의 안건 1~3이 되고, '
                        '나머지와 제목이 "기타"인 안건은 기타에 들어갑니다.'
                  : '목록 칸은 한 줄에 한 항목씩 적습니다. 안건 제목이 양식의 칸 이름'
                        '(${meeting.sectionTitles.join(', ')})과 같아야 그 칸에 들어가고, '
                        '아니면 기타에 들어갑니다.',
              style: TextStyle(color: WorkspaceColors.muted, height: 1.5),
            ),
            const SizedBox(height: 20),
            for (final (i, draft) in drafts.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: _AgendaEditCard(
                  key: ObjectKey(draft),
                  number: i + 1,
                  draft: draft,
                  onChanged: _changed,
                  onDelete: () => setState(() {
                    drafts.remove(draft);
                    _dirty = true;
                  }),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () => setState(() {
                        drafts.add(AgendaDraft.empty());
                        _dirty = true;
                      }),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('안건 추가'),
              ),
            ),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _saving ? null : _leave,
                  child: const Text('취소'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  // 변경사항이 없으면 비활성화
                  onPressed: (_saving || !_dirty) ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('저장'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AgendaEditCard extends StatefulWidget {
  const _AgendaEditCard({
    super.key,
    required this.number,
    required this.draft,
    required this.onChanged,
    required this.onDelete,
  });

  final int number;
  final AgendaDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onDelete;

  @override
  State<_AgendaEditCard> createState() => _AgendaEditCardState();
}

class _AgendaEditCardState extends State<_AgendaEditCard> {
  late final AgendaDraft d = widget.draft;

  Widget _field({
    required String label,
    required String initial,
    required void Function(String) set,
    String? hint,
    bool multiline = true,
  }) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: TextFormField(
      initialValue: initial,
      minLines: multiline ? 2 : 1,
      maxLines: multiline ? null : 1,
      keyboardType: multiline ? TextInputType.multiline : TextInputType.text,
      decoration: InputDecoration(labelText: label, hintText: hint),
      onChanged: (v) {
        set(v);
        widget.onChanged();
      },
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 12, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(
                  '안건 ${widget.number}',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: WorkspaceColors.primary,
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: '이 안건 삭제',
                  onPressed: widget.onDelete,
                  icon: const Icon(Icons.delete_outline),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(
                    label: '안건 제목',
                    hint: '새 안건 제목',
                    initial: d.agenda,
                    multiline: false,
                    set: (v) => d.agenda = v,
                  ),
                  _field(
                    label: '내용 요약',
                    initial: d.content,
                    set: (v) => d.content = v,
                  ),
                  _field(
                    label: '주요 의견',
                    initial: d.discussions,
                    set: (v) => d.discussions = v,
                  ),
                  _field(
                    label: '발언자별 정리',
                    initial: d.speakerPoints,
                    set: (v) => d.speakerPoints = v,
                  ),
                  _field(
                    label: '한 일',
                    initial: d.completed,
                    set: (v) => d.completed = v,
                  ),
                  _field(
                    label: '할 일',
                    initial: d.actions,
                    set: (v) => d.actions = v,
                  ),
                  _field(
                    label: '결론',
                    initial: d.decision,
                    set: (v) => d.decision = v,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
