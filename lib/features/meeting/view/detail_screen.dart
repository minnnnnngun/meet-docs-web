import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/clock_provider.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/app_modal.dart';
import '../meeting_actions.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import '../../processing/processing_provider.dart';
import '../export/minutes_download.dart';
import '../export/minutes_exporter.dart';
import 'fixed_meeting_minutes.dart';

class DetailScreen extends ConsumerWidget {
  final String meetingId;
  const DetailScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));

    final textTheme = Theme.of(context).textTheme;
    return WorkspaceScaffold(
      title: '회의록 상세',
      body: meetingAsync.when(
        data: (meeting) => SingleChildScrollView(
          child: WorkspacePage(
            maxWidth: 940,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/'),
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('돌아가기'),
                ),
                const SizedBox(height: 12),
                Text(meeting.title, style: textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  meeting.formattedDate,
                  style: const TextStyle(color: WorkspaceColors.muted),
                ),
                if (meeting.participants != null &&
                    meeting.participants!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '참석자: ${meeting.participants}',
                      style: const TextStyle(color: WorkspaceColors.muted),
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MeetingStatusBadge(meeting, fontSize: 12),
                    OutlinedButton.icon(
                      onPressed: () =>
                          renameMeeting(context, ref, meetingId, meeting.title),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('이름 변경'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/transcript/$meetingId'),
                      icon: const Icon(Icons.article_outlined, size: 18),
                      label: const Text('원문 보기'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (meeting.status == MeetingStatus.completed ||
                    meeting.agendaItems.isNotEmpty)
                  FixedMeetingMinutes(
                    items: meeting.agendaItems,
                    sectionTitles: meeting.sectionTitles,
                    buildActions: (item) => item.id.isEmpty
                        ? null
                        : _ActionChecklist(
                            key: ValueKey(item.id),
                            item: item,
                            meetingId: meetingId,
                          ),
                  )
                else
                  _IncompleteNotice(
                    meeting: meeting,
                    stalled:
                        !ref.watch(processingProvider).contains(meeting.id) &&
                        meeting.isStalled(nowFrom(ref)),
                  ),
                const SizedBox(height: 16),
                _RawTextEditSection(meeting: meeting),
                const SizedBox(height: 16),
                _SaveSection(meeting: meeting),
              ],
            ),
          ),
        ),
        loading: () => const LoadingView(),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(meetingDetailProvider(meetingId)),
        ),
      ),
    );
  }
}

// 아직 안건 정리가 없을 때(처리 중/실패/중단) 상태에 맞는 안내 + 다음 행동 제시
class _IncompleteNotice extends StatelessWidget {
  final Meeting meeting;
  final bool stalled;
  const _IncompleteNotice({required this.meeting, required this.stalled});

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, title, desc, actionLabel) = stalled
        ? (
            Icons.pause_circle_outline,
            WorkspaceColors.muted,
            '처리가 중단되었어요',
            '처리가 중단되었습니다. 음성 파일을 다시 올려 주세요.',
            '다른 파일 선택',
          )
        : meeting.status == MeetingStatus.failed
        ? (
            Icons.error_outline,
            const Color(0xFFA32D2D),
            '변환에 실패했어요',
            meeting.error ?? '음성을 회의록으로 정리하는 중 문제가 생겼어요.',
            '자세히 보기',
          )
        : (
            Icons.autorenew,
            WorkspaceColors.primary,
            '회의록을 만들고 있어요',
            '음성을 텍스트로 바꾸고 AI가 안건별로 정리하는 중이에요.',
            '진행 상황 보기',
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 40, color: iconColor),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            desc,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: WorkspaceColors.muted),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => stalled
                ? context.go('/')
                : context.push('/result/${meeting.id}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: WorkspaceColors.primary,
              side: const BorderSide(color: WorkspaceColors.line),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

// 할 일 체크리스트. 체크·삭제는 Firestore에 바로 쓰고, 화면은 실시간 구독이 갱신한다.
class _ActionChecklist extends ConsumerWidget {
  final AgendaItem item;
  final String meetingId;
  const _ActionChecklist({
    super.key,
    required this.item,
    required this.meetingId,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = item.actionItems;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '할 일',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: WorkspaceColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          for (var i = 0; i < actions.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                children: [
                  SizedBox(
                    width: 44,
                    height: 44,
                    child: Checkbox(
                      value: item.isActionChecked(i),
                      onChanged: (v) => setActionChecked(
                        context,
                        ref,
                        meetingId,
                        item.id,
                        i,
                        actions[i],
                        v ?? false,
                      ),
                      activeColor: WorkspaceColors.primaryDeep,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      actions[i],
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.4,
                        color: item.isActionChecked(i)
                            ? WorkspaceColors.muted
                            : WorkspaceColors.ink,
                        decoration: item.isActionChecked(i)
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => deleteActionItem(
                      context,
                      ref,
                      meetingId,
                      item.id,
                      i,
                      actions[i],
                    ),
                    icon: const Icon(Icons.close, size: 18),
                    color: WorkspaceColors.muted,
                    tooltip: '할 일 삭제',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SaveSection extends ConsumerStatefulWidget {
  final Meeting meeting;
  const _SaveSection({required this.meeting});

  @override
  ConsumerState<_SaveSection> createState() => _SaveSectionState();
}

class _SaveSectionState extends ConsumerState<_SaveSection> {
  String? _loadingPlatform;

  Future<void> _preview() => _withMarkdown(
    '_preview',
    (markdown) =>
        _showMarkdownDialog('미리보기', markdown, icon: Icons.visibility_outlined),
  );

  Future<void> _downloadMarkdown() =>
      _downloadFile(MinutesFormat.markdown, 'markdown');

  Future<void> _withMarkdown(
    String platform,
    void Function(String) onReady,
  ) async {
    setState(() => _loadingPlatform = platform);
    try {
      // 체크 변경까지 반영된 최신 회의(실시간 구독 값)로 만든다.
      onReady(MinutesExporter.toMarkdown(widget.meeting));
    } catch (e) {
      if (mounted) {
        final label = platform == '_preview' ? '미리보기' : '다운로드';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label 실패: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPlatform = null);
    }
  }

  // 마크다운을 모달로 렌더링 (복사 버튼 포함)
  void _showMarkdownDialog(
    String title,
    String markdown, {
    IconData icon = Icons.article_outlined,
  }) {
    showAppModal(
      context: context,
      builder: (ctx) => AppModal(
        title: title,
        icon: icon,
        width: 660,
        maxHeight: 720,
        scrollable: false,
        content: Container(
          decoration: BoxDecoration(
            color: WorkspaceColors.soft,
            border: Border.all(color: WorkspaceColors.line),
            borderRadius: BorderRadius.circular(16),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
          child: Markdown(
            data: markdown,
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 12),
          ),
        ),
        actions: [
          AppModalButton.secondary(
            label: '복사',
            icon: Icons.copy_rounded,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: markdown));
              if (mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('복사했어요')));
              }
            },
          ),
          AppModalButton(label: '닫기', onPressed: () => Navigator.pop(ctx)),
        ],
      ),
    );
  }

  Future<void> _downloadFile(MinutesFormat format, String platform) async {
    setState(() => _loadingPlatform = platform);
    await downloadMinutes(context, widget.meeting, format);
    if (mounted) setState(() => _loadingPlatform = null);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '내보내기',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 16),
          // 미리보기 버튼 (공통, 하나)
          OutlinedButton.icon(
            onPressed: _loadingPlatform == '_preview' ? null : _preview,
            icon: _loadingPlatform == '_preview'
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.visibility_outlined, size: 18),
            label: const Text('미리보기'),
            style: OutlinedButton.styleFrom(
              foregroundColor: WorkspaceColors.primary,
              side: const BorderSide(color: WorkspaceColors.line),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '다운로드',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _DownloadButton(
                label: '마크다운',
                icon: Icons.description_outlined,
                loading: _loadingPlatform == 'markdown',
                onTap: _downloadMarkdown,
              ),
              _DownloadButton(
                label: 'PDF',
                icon: Icons.picture_as_pdf_outlined,
                loading: _loadingPlatform == 'pdf',
                onTap: () => _downloadFile(MinutesFormat.pdf, 'pdf'),
              ),
              _DownloadButton(
                label: 'Word',
                icon: Icons.article_outlined,
                loading: _loadingPlatform == 'docx',
                onTap: () => _downloadFile(MinutesFormat.docx, 'docx'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DownloadButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final VoidCallback onTap;
  const _DownloadButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: WorkspaceColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
        ),
        child: loading
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      '$label 다운로드',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _RawTextEditSection extends ConsumerStatefulWidget {
  final Meeting meeting;
  const _RawTextEditSection({required this.meeting});

  @override
  ConsumerState<_RawTextEditSection> createState() =>
      _RawTextEditSectionState();
}

class _RawTextEditSectionState extends ConsumerState<_RawTextEditSection> {
  bool _isEditMode = false;
  // 전사 원문은 길어서 화면을 다 잡아먹으므로 기본은 접어두고 버튼으로 펼친다
  bool _expanded = false;
  late TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('내용을 입력해주세요')));
      return;
    }
    // 원문을 저장하고 AI 정리를 다시 한다. 진행 상태는 회의 문서(analyzing)로 보인다.
    ref
        .read(processingProvider.notifier)
        .reanalyze(
          widget.meeting.id,
          text,
          widget.meeting.sectionTitles,
          participants: widget.meeting.participantList,
        );
    setState(() => _isEditMode = false);
  }

  @override
  Widget build(BuildContext context) {
    final meeting = widget.meeting;
    // 중단된 재정리는 진행 중으로 보지 않아 "수정"으로 다시 시도할 수 있게 한다.
    final reanalyzing =
        ref.watch(processingProvider).contains(meeting.id) ||
        (meeting.status == MeetingStatus.analyzing &&
            !meeting.isStalled(nowFrom(ref)));
    final rawText = meeting.rawText ?? '';
    if (rawText.isEmpty) {
      return const SizedBox.shrink();
    }

    // 편집 중이 아닐 때는 재정리 등으로 바뀐 최신 원문을 따른다.
    if (!_isEditMode && _controller.text != rawText) {
      _controller.text = rawText;
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text('원문', style: Theme.of(context).textTheme.titleMedium),
              Text(
                '${rawText.length}자',
                style: const TextStyle(
                  fontSize: 13,
                  color: WorkspaceColors.muted,
                ),
              ),
              if (!_isEditMode && !reanalyzing)
                TextButton.icon(
                  // 수정하려면 내용이 보여야 하므로 함께 펼친다
                  onPressed: () => setState(() {
                    _isEditMode = true;
                    _expanded = true;
                  }),
                  icon: const Icon(Icons.edit, size: 16),
                  label: const Text('수정'),
                )
              else if (!_isEditMode && reanalyzing)
                // 저장은 끝났고 백그라운드 재정리를 폴링 중인 동안 표시.
                // 이 구간엔 "수정"을 다시 누를 수 없게 막아 중복 재정리를 방지한다.
                const Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    Text(
                      '다시 정리하는 중...',
                      style: TextStyle(
                        fontSize: 13,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_isEditMode)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _controller,
                  maxLines: 8,
                  minLines: 4,
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    hintText: '텍스트를 입력하세요',
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    ElevatedButton.icon(
                      onPressed: reanalyzing ? null : _save,
                      icon: reanalyzing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.save, size: 16),
                      label: Text(reanalyzing ? '정리 중' : '저장하고 다시 정리'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: WorkspaceColors.primary,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: reanalyzing
                          ? null
                          : () {
                              _controller.text = rawText;
                              setState(() => _isEditMode = false);
                            },
                      icon: const Icon(Icons.close, size: 16),
                      label: const Text('취소'),
                    ),
                  ],
                ),
              ],
            )
          else if (!_expanded)
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => setState(() => _expanded = true),
                icon: const Icon(Icons.unfold_more, size: 18),
                label: const Text('전체 텍스트 확인하기'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: WorkspaceColors.primary,
                  side: const BorderSide(color: WorkspaceColors.line),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: WorkspaceColors.soft,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: WorkspaceColors.line),
                  ),
                  child: SelectableText(
                    rawText,
                    style: const TextStyle(fontSize: 14, height: 1.6),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => setState(() => _expanded = false),
                    icon: const Icon(Icons.unfold_less, size: 16),
                    label: const Text('접기'),
                    style: TextButton.styleFrom(
                      foregroundColor: WorkspaceColors.muted,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
