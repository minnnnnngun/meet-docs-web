import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../recording/recording_dialog.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/web_file_picker.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/upload_title_dialog.dart';
import '../../meeting/provider/meeting_provider.dart';
import '../../meeting/model/meeting_model.dart';
import '../../processing/audio/audio_preparer.dart';
import '../../processing/processing_provider.dart';
import '../../template/model/template_model.dart';
import '../../template/provider/template_provider.dart';
import 'guest_banner.dart';
import '../../../core/network/error_message.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, this.templateId});

  final String? templateId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetings = ref.watch(meetingsProvider);

    return WorkspaceScaffold(
      title: '홈',
      body: SingleChildScrollView(
        child: WorkspacePage(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const GuestBanner(),
              _UploadWorkspace(
                key: ValueKey(templateId),
                initialTemplateId: templateId,
              ),
              const SizedBox(height: 28),
              _RecentPanel(
                title: '최근 회의록',
                icon: Icons.description_outlined,
                onViewAll: () => context.go('/history'),
                child: meetings.when(
                  data: (items) => items.isEmpty
                      ? const _ListNotice('저장된 회의록이 없습니다.')
                      : LayoutBuilder(
                          builder: (context, bounds) {
                            final recent = items.take(6).toList();
                            if (bounds.maxWidth < 720) {
                              return Column(
                                children: [
                                  for (final item in recent)
                                    _MeetingItem(meeting: item),
                                ],
                              );
                            }
                            // 넓은 화면은 두 열.
                            final half = (recent.length + 1) ~/ 2;
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                for (final column in [
                                  recent.take(half),
                                  recent.skip(half),
                                ])
                                  Expanded(
                                    child: Column(
                                      children: [
                                        for (final item in column)
                                          _MeetingItem(meeting: item),
                                      ],
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                  loading: () => const _ListNotice('회의록 불러오는 중', loading: true),
                  error: (error, _) => _ListNotice(
                    friendlyError(error),
                    onRetry: () => ref.invalidate(meetingsProvider),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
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
  }) async {
    if (_busy) return;
    final selectedTemplateId = _templateId.isEmpty ? null : _templateId;
    setState(() {
      _busy = true;
      _status = record ? '녹음 중' : '음성 파일 선택 중';
    });
    try {
      final picked = await (record ? _recordAudio() : _pickAudio());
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
    final form = Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const _IconTile(Icons.upload_file_outlined, size: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '음성 파일 업로드',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            InputDecorator(
              decoration: const InputDecoration(labelText: '회의록 양식'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  isDense: true,
                  value: _templateId,
                  onChanged: _busy
                      ? null
                      : (id) {
                          if (id != null) setState(() => _templateId = id);
                        },
                  items: [
                    for (final entry in options.entries)
                      DropdownMenuItem(
                        value: entry.key,
                        child: Text(
                          entry.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (selectedName == null)
                      DropdownMenuItem(
                        value: _templateId,
                        enabled: false,
                        child: Text(
                          templates.isLoading ? '양식 불러오는 중' : '선택한 양식이 없습니다',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (templates.hasError ||
                selectedName == null && !templates.isLoading)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => ref.invalidate(templatesProvider),
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('맞춤 양식 다시 불러오기'),
                ),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy || selectedName == null
                  ? null
                  : () => _pickAndUpload(
                      selectedName,
                      selectedSections,
                      selectedParticipants,
                    ),
              icon: const Icon(Icons.folder_open_rounded),
              label: const Text('파일 선택'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: _busy || selectedName == null
                  ? null
                  : () => _pickAndUpload(
                      selectedName,
                      selectedSections,
                      selectedParticipants,
                      record: true,
                    ),
              icon: const Icon(Icons.mic_rounded),
              label: const Text('지금 녹음하기'),
            ),
            const SizedBox(height: 8),
            Semantics(
              liveRegion: _busy,
              child: Text(
                _busy
                    ? _status
                    : 'MP3, WAV, M4A, WEBM 등 · 최대 $maxUploadMb MB · 2시간 이하',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: WorkspaceColors.muted,
                  fontSize: 13,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 760;
        final intro = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              container: true,
              header: true,
              child: Text(
                '음성 파일로\n회의록 만들기',
                style: TextStyle(
                  color: WorkspaceColors.ink,
                  fontSize: wide ? 47 : 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.2,
                  height: 1.12,
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '양식을 고르고 파일을 올리면 AI가 안건과 결론을 정리합니다.',
              style: TextStyle(
                color: WorkspaceColors.muted,
                fontSize: 16,
                height: 1.5,
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: () => context.go('/templates'),
              icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
              label: const Text('회의 템플릿 관리'),
              style: TextButton.styleFrom(
                foregroundColor: WorkspaceColors.primaryDeep,
                padding: const EdgeInsets.symmetric(horizontal: 0),
              ),
            ),
          ],
        );
        return DecoratedBox(
          decoration: BoxDecoration(
            gradient: WorkspaceColors.heroGradient,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.white, width: 1.5),
          ),
          child: Padding(
            padding: EdgeInsets.all(wide ? 28 : 18),
            child: wide
                ? Row(
                    children: [
                      Expanded(child: intro),
                      const SizedBox(width: 28),
                      SizedBox(width: 370, child: form),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [intro, const SizedBox(height: 12), form],
                  ),
          ),
        );
      },
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.size = 36});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: WorkspaceColors.primarySoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(icon, size: 20, color: WorkspaceColors.primary),
    );
  }
}

class _RecentPanel extends StatelessWidget {
  const _RecentPanel({
    required this.title,
    required this.icon,
    required this.onViewAll,
    required this.child,
  });

  final String title;
  final IconData icon;
  final VoidCallback onViewAll;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 9, 9, 9),
            child: Row(
              children: [
                _IconTile(icon),
                const SizedBox(width: 10),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: onViewAll,
                  iconAlignment: IconAlignment.end,
                  icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                  label: const Text('전체 보기'),
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1),
          child,
        ],
      ),
    );
  }
}

class _MeetingItem extends StatelessWidget {
  const _MeetingItem({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => context.push(
          meeting.status == MeetingStatus.completed
              ? '/detail/${meeting.id}'
              : '/result/${meeting.id}',
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meeting.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${meeting.createdAt.month}월 ${meeting.createdAt.day}일',
                      style: const TextStyle(
                        fontSize: 13,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MeetingStatusBadge(meeting),
              const SizedBox(width: 6),
              const Icon(
                Icons.chevron_right_rounded,
                size: 17,
                color: WorkspaceColors.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ListNotice extends StatelessWidget {
  const _ListNotice(this.message, {this.loading = false, this.onRetry});

  final String message;
  final bool loading;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        children: [
          if (loading) ...[
            const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(height: 10),
          ],
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: WorkspaceColors.muted, height: 1.4),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
