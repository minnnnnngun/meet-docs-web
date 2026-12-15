import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../recording/recording_dialog.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/todo_check.dart';
import '../../../core/utils/file_drop.dart';
import '../../../core/utils/web_file_picker.dart';
import '../../../shared/widgets/meeting_chip.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/upload_title_dialog.dart';
import '../../meeting/meeting_actions.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../../meeting/model/meeting_model.dart';
import '../../processing/audio/audio_preparer.dart';
import '../../processing/processing_provider.dart';
import '../../template/model/template_model.dart';
import '../../template/provider/template_provider.dart';
import '../../todo/model/todo_entry.dart';
import '../dashboard.dart';
import 'guest_banner.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/rising_arrows.dart';
import '../../../core/network/error_message.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// "12월 14일 22:07"
String shortDateTime(DateTime d) {
  final l = d.toLocal();
  return '${l.month}월 ${l.day}일 ${_two(l.hour)}:${_two(l.minute)}';
}

/// "12월 14일 오후 10:07"
String koreanDateTime(DateTime d) {
  final l = d.toLocal();
  final pm = l.hour >= 12;
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '${l.month}월 ${l.day}일 ${pm ? '오후' : '오전'} $h:${_two(l.minute)}';
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.templateId});

  final String? templateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingsAsync = ref.watch(meetingsWithAgendaProvider);
    final todosAsync = ref.watch(todosProvider);
    final meetings = meetingsAsync.valueOrNull ?? const <Meeting>[];
    final todos = todosAsync.valueOrNull ?? const <TodoEntry>[];

    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GuestBanner(),
        _StatsRow(
          stats: dashboardStats(meetings, todos),
          loading: !meetingsAsync.hasValue || !todosAsync.hasValue,
        ),
        const SizedBox(height: 28),
        _UploadWorkspace(
          key: ValueKey(templateId),
          initialTemplateId: templateId,
        ),
        const SizedBox(height: 44),
        _SectionHeader(
          title: '다가오는 할 일',
          trailing: IconButton.filledTonal(
            tooltip: '할 일 모두 보기',
            onPressed: () => context.go('/todos'),
            style: IconButton.styleFrom(
              backgroundColor: WorkspaceColors.primarySoft,
              foregroundColor: WorkspaceColors.primary,
              fixedSize: const Size(48, 48),
            ),
            icon: const Icon(Icons.add),
          ),
        ),
        const SizedBox(height: 12),
        todosAsync.when(
          data: (list) {
            final upcoming = upcomingTodos(list);
            return upcoming.isEmpty
                ? const _ListNotice('아직 정리된 할 일이 없어요.')
                : Column(
                    children: [
                      Divider(height: 1, color: WorkspaceColors.line),
                      for (final (i, t) in upcoming.indexed)
                        FadeSlideIn(
                          key: ValueKey(
                            '${t.meetingId}/${t.agendaItemId}/${t.index}',
                          ),
                          index: i,
                          child: _TodoRow(entry: t),
                        ),
                    ],
                  );
          },
          loading: () => const SkeletonRows(count: 3),
          error: (e, _) => _ListNotice(
            friendlyError(e),
            onRetry: () => ref.invalidate(todosProvider),
          ),
        ),
        const SizedBox(height: 44),
        _SectionHeader(
          title: '최근 회의록',
          trailing: TextButton(
            onPressed: () => context.go('/history'),
            child: const Text(
              '전체 보기',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
        const SizedBox(height: 12),
        meetingsAsync.when(
          data: (items) => items.isEmpty
              ? const _ListNotice('저장된 회의록이 없습니다.')
              : Column(
                  children: [
                    Divider(height: 1, color: WorkspaceColors.line),
                    for (final (i, m) in items.take(4).indexed)
                      FadeSlideIn(
                        key: ValueKey(m.id),
                        index: i,
                        child: _MeetingRow(meeting: m),
                      ),
                  ],
                ),
          loading: () => const SkeletonRows(count: 4, leading: 0),
          error: (e, _) => _ListNotice(
            friendlyError(e),
            onRetry: () => ref.invalidate(meetingsWithAgendaProvider),
          ),
        ),
      ],
    );

    return WorkspaceScaffold(
      title: '홈',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 1180,
          child: LayoutBuilder(
            builder: (context, bounds) {
              final activity = _ActivityPanel(
                events: buildActivity(meetings),
                loading: !meetingsAsync.hasValue,
              );
              if (bounds.maxWidth < 1000) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [main, const SizedBox(height: 44), activity],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: main),
                  const SizedBox(width: 56),
                  SizedBox(width: 320, child: activity),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.stats, this.loading = false});

  final DashboardStats stats;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final items = [
      ('회의록', stats.meetings, WorkspaceColors.ink),
      ('남은 할 일', stats.pending, WorkspaceColors.ink),
      ('한 일', stats.done, WorkspaceColors.primary),
      ('처리 실패', stats.failed, WorkspaceColors.danger),
    ];
    return LayoutBuilder(
      builder: (context, bounds) {
        // 넓으면 한 줄에 넷, 좁으면 둘씩.
        final perRow = bounds.maxWidth >= 520 ? 4 : 2;
        return Wrap(
          runSpacing: 16,
          children: [
            for (final (label, value, color) in items)
              SizedBox(
                width: bounds.maxWidth / perRow,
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
                            value: value,
                            style: TextStyle(
                              fontSize: 36,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.8,
                              color: color,
                            ),
                          ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: WorkspaceColors.ink,
              ),
            ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _TodoRow extends ConsumerWidget {
  const _TodoRow({required this.entry});

  final TodoEntry entry;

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
        padding: const EdgeInsets.symmetric(vertical: 14),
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
            const SizedBox(width: 6),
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
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: WorkspaceColors.ink,
                      ),
                    ),
                    if (entry.agenda.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        entry.agenda,
                        style: TextStyle(
                          fontSize: 14,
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
              child: MeetingChip(entry.meetingTitle),
            ),
          ],
        ),
      ),
    );
  }
}

class _MeetingRow extends StatelessWidget {
  const _MeetingRow({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final subtitle = meetingSubtitle(meeting);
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
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meeting.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: WorkspaceColors.ink,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 16),
            Text(
              shortDateTime(meeting.createdAt),
              style: TextStyle(fontSize: 14, color: WorkspaceColors.muted),
            ),
            const SizedBox(width: 16),
            MeetingStatusBadge(meeting, fontSize: 12),
          ],
        ),
      ),
    );
  }
}

class _ActivityPanel extends StatelessWidget {
  const _ActivityPanel({required this.events, this.loading = false});

  final List<ActivityEvent> events;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            '활동',
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.6,
              color: WorkspaceColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 20),
        if (loading)
          const SkeletonRows(count: 3, leading: 12, trailing: false)
        else if (events.isEmpty)
          Text('아직 활동이 없어요.', style: TextStyle(color: WorkspaceColors.muted))
        else
          for (final (i, e) in events.indexed)
            FadeSlideIn(
              key: ValueKey('${e.subject}/${e.message}/${e.at}'),
              index: i,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 22,
                      child: Column(
                        children: [
                          const SizedBox(height: 4),
                          Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: e.failed
                                    ? WorkspaceColors.danger
                                    : WorkspaceColors.primary,
                                width: 2.4,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              width: 1,
                              color: i == events.length - 1
                                  ? Colors.transparent
                                  : WorkspaceColors.line,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: e.subject,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  TextSpan(
                                    text: e.message.startsWith('가 ')
                                        ? e.message
                                        : ' ${e.message}',
                                  ),
                                ],
                              ),
                              style: TextStyle(
                                fontSize: 15.5,
                                height: 1.45,
                                color: WorkspaceColors.ink,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              koreanDateTime(e.at),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: WorkspaceColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _UploadWorkspace extends ConsumerStatefulWidget {
  const _UploadWorkspace({super.key, this.initialTemplateId});

  final String? initialTemplateId;

  @override
  ConsumerState<_UploadWorkspace> createState() => _UploadWorkspaceState();
}

class _UploadWorkspaceState extends ConsumerState<_UploadWorkspace> {
  // '' = 기본 양식
  late String _templateId = widget.initialTemplateId ?? '';
  bool _busy = false;
  String _status = '';

  // 파일을 창 위로 끌고 오는 중인지, 놓으면 쓸 현재 양식 정보.
  bool _hover = false;
  FileDropTarget? _dropTarget;
  final _dropSubs = <StreamSubscription<Object?>>[];
  void Function(PickedFile file)? _onDrop;

  void _bindDrop(FileDropTarget target) {
    if (identical(target, _dropTarget)) return;
    _unbindDrop();
    _dropTarget = target;
    _dropSubs.addAll([
      target.hovering.listen((h) {
        if (mounted && h != _hover) setState(() => _hover = h);
      }),
      target.drops.listen((file) => _onDrop?.call(file)),
    ]);
  }

  void _unbindDrop() {
    for (final s in _dropSubs) {
      s.cancel();
    }
    _dropSubs.clear();
  }

  @override
  void dispose() {
    _unbindDrop();
    super.dispose();
  }

  /// 파일 선택.
  Future<PickedFile?> _pickAudio() => pickFile(allowedAudioExtensions);

  /// 사이트에서 바로 녹음.
  Future<PickedFile?> _recordAudio() async {
    final audio = await showRecordingDialog(context);
    if (audio == null) return null;
    return PickedFile(
      audio.bytes,
      recordingFileName(DateTime.now(), audio.extension),
    );
  }

  Future<void> _pickAndUpload(
    String templateName,
    List<String> sections,
    List<String> participants, {
    bool record = false,
    PickedFile? dropped,
  }) async {
    if (_busy) return;
    final selectedTemplateId = _templateId.isEmpty ? null : _templateId;
    setState(() {
      _busy = true;
      _status = dropped != null
          ? '파일 확인 중'
          : record
          ? '녹음 중'
          : '음성 파일 선택 중';
    });
    try {
      final picked = dropped ?? await (record ? _recordAudio() : _pickAudio());
      if (picked == null || !mounted) return;

      final invalid = validateAudioFile(picked.name, picked.bytes.length);
      if (invalid != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(invalid)));
        return;
      }

      final base = picked.name.replaceAll(RegExp(r'\.[^.]+$'), '').trim();
      final title = await showUploadTitleDialog(
        context,
        initialValue: base.isEmpty ? '업로드된 음성' : base,
        templateName: templateName,
      );
      if (title == null || !mounted) return;

      setState(() => _status = '회의 생성 중');
      final meetingId = await ref
          .read(meetingRepositoryProvider)
          .create(
            title: title,
            audioFileName: picked.name,
            templateId: selectedTemplateId,
            sectionTitles: sections,
            participants: participants,
          );
      // 처리는 화면과 따로 진행된다(결과 화면에서 진행 상황을 본다).
      ref
          .read(processingProvider.notifier)
          .start(
            meetingId,
            picked.bytes,
            picked.name,
            sections,
            participants: participants,
          );
      if (mounted) context.go('/result/$meetingId');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('시작 실패: ${friendlyError(error)}')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final templates = ref.watch(templatesProvider);
    final templateList = templates.valueOrNull ?? const <Template>[];
    final options = {
      '': defaultMeetingTemplateName,
      for (final template in templateList) template.id: template.name,
    };
    final selectedName = options[_templateId];
    final selectedSections = [
      for (final t in templateList)
        if (t.id == _templateId) ...t.agendaItems,
    ];
    final selectedParticipants = [
      for (final t in templateList)
        if (t.id == _templateId) ...t.participants,
    ];
    final disabled = _busy || selectedName == null;

    _bindDrop(ref.watch(fileDropProvider));
    _onDrop = (file) {
      if (disabled || !mounted) return;
      _pickAndUpload(
        selectedName,
        selectedSections,
        selectedParticipants,
        dropped: file,
      );
    };
    final hover = _hover && !disabled;

    final pickerLabel =
        selectedName ?? (templates.isLoading ? '양식 불러오는 중' : '선택한 양식이 없습니다');
    // 기본 DropdownButton은 메뉴가 버튼 위에 겹쳐 열려서, 버튼 아래로 여는 메뉴를 쓴다.
    final picker = MenuAnchor(
      alignmentOffset: const Offset(0, 6),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(WorkspaceColors.surface),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(6),
        shadowColor: WidgetStatePropertyAll(
          Colors.black.withValues(alpha: 0.18),
        ),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(6)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: WorkspaceColors.line),
          ),
        ),
      ),
      menuChildren: [
        for (final entry in options.entries)
          MenuItemButton(
            key: ValueKey('template-menu-${entry.key}'),
            onPressed: () => setState(() => _templateId = entry.key),
            style: ButtonStyle(
              minimumSize: const WidgetStatePropertyAll(Size(240, 44)),
              padding: const WidgetStatePropertyAll(
                EdgeInsets.symmetric(horizontal: 12),
              ),
              shape: WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            trailingIcon: entry.key == _templateId
                ? Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: WorkspaceColors.primary,
                  )
                : const SizedBox(width: 18),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                entry.value,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: entry.key == _templateId
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
            ),
          ),
      ],
      builder: (context, controller, _) => InkWell(
        key: const ValueKey('template-picker'),
        borderRadius: BorderRadius.circular(999),
        onTap: _busy
            ? null
            : () => controller.isOpen ? controller.close() : controller.open(),
        child: Container(
          height: 46,
          padding: const EdgeInsets.only(left: 16, right: 10),
          decoration: BoxDecoration(
            color: WorkspaceColors.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: WorkspaceColors.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: Text(
                  pickerLabel,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: _busy ? WorkspaceColors.muted : WorkspaceColors.ink,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              AnimatedRotation(
                turns: controller.isOpen ? 0.5 : 0,
                duration: const Duration(milliseconds: 180),
                child: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: WorkspaceColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return AnimatedScale(
      scale: hover ? 1.015 : 1,
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: hover
              ? WorkspaceColors.primarySoft.withValues(alpha: 0.6)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(18),
        ),
        child: CustomPaint(
          painter: _DashedBorderPainter(
            color: hover ? WorkspaceColors.primary : WorkspaceColors.line,
            radius: 18,
            width: hover ? 2 : 1.2,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 26, 28, 26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    RisingArrows(size: 48, active: hover || _busy),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            hover ? '여기에 놓으면 바로 시작해요' : '음성 파일로 회의록 만들기',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: WorkspaceColors.ink,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Semantics(
                            liveRegion: _busy,
                            child: Text(
                              _busy
                                  ? _status
                                  : '파일을 여기로 끌어다 놓아도 돼요 · MP3, WAV, M4A, WEBM · 최대 ${maxUploadMb}MB · 2시간 이하',
                              style: TextStyle(
                                fontSize: 14,
                                color: WorkspaceColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('양식', style: TextStyle(color: WorkspaceColors.muted)),
                    picker,
                    FilledButton(
                      onPressed: disabled
                          ? null
                          : () => _pickAndUpload(
                              selectedName,
                              selectedSections,
                              selectedParticipants,
                            ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      child: const Text('파일 선택'),
                    ),
                    OutlinedButton.icon(
                      onPressed: disabled
                          ? null
                          : () => _pickAndUpload(
                              selectedName,
                              selectedSections,
                              selectedParticipants,
                              record: true,
                            ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 46),
                      ),
                      icon: const Icon(Icons.mic_none_rounded, size: 18),
                      label: const Text('지금 녹음하기'),
                    ),
                  ],
                ),
                if (templates.hasError ||
                    selectedName == null && !templates.isLoading)
                  TextButton.icon(
                    onPressed: () => ref.invalidate(templatesProvider),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const Text('맞춤 양식 다시 불러오기'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  _DashedBorderPainter({
    required this.color,
    required this.radius,
    this.width = 1.2,
  });

  final Color color;
  final double radius;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 4.5), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter old) =>
      old.color != color || old.width != width;
}

class _ListNotice extends StatelessWidget {
  const _ListNotice(this.message, {this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: WorkspaceColors.muted, height: 1.4),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
