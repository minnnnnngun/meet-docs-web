import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../core/constants/api_constants.dart';
import '../../../core/network/error_message.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/status_badge.dart';
import '../meeting_actions.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import '../../template/model/format_template_model.dart';
import '../../template/provider/format_template_provider.dart';

class DetailScreen extends ConsumerWidget {
  final int meetingId;
  const DetailScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: Row(
        children: [
          const Sidebar(),
          const VerticalDivider(width: 1),
          Expanded(
            child: meetingAsync.when(
              data: (meeting) => SingleChildScrollView(
                padding: const EdgeInsets.all(40),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          // 이전 화면이 있으면 그곳으로, 없으면(직접 진입) 홈으로
                          onPressed: () =>
                              context.canPop() ? context.pop() : context.go('/'),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          meeting.title,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        IconButton(
                          onPressed: () => renameMeeting(
                            context,
                            ref,
                            meetingId,
                            meeting.title,
                          ),
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          color: const Color(0xFF378ADD),
                          tooltip: '이름 변경',
                          splashRadius: 20,
                        ),
                        const SizedBox(width: 4),
                        StatusBadge(
                          statusLabel: meeting.statusLabel,
                          fontSize: 12,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Padding(
                      padding: const EdgeInsets.only(left: 56),
                      child: Text(
                        meeting.formattedDate,
                        style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                      ),
                    ),
                    if (meeting.participants != null &&
                        meeting.participants!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(left: 56, top: 4),
                        child: Text(
                          '참석자: ${meeting.participants}',
                          style: TextStyle(
                            fontSize: 14,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(left: 56),
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/transcript/$meetingId'),
                        icon: const Icon(Icons.article_outlined, size: 16),
                        label: const Text('음성 원본 보기'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF378ADD),
                          side: const BorderSide(color: Color(0xFF378ADD)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    ...meeting.agendaItems.map(
                      (item) => _AgendaCard(item: item, meetingId: meetingId),
                    ),
                    if (meeting.agendaItems.isEmpty)
                      _IncompleteNotice(
                        meetingId: meetingId,
                        statusLabel: meeting.statusLabel,
                      ),
                    const SizedBox(height: 24),
                    _RawTextEditSection(meetingId: meetingId),
                    const SizedBox(height: 24),
                    _SaveSection(meetingId: meetingId),
                  ],
                ),
              ),
              loading: () => const LoadingView(),
              error: (e, _) => ErrorRetryView(
                error: e,
                onRetry: () => ref.invalidate(meetingDetailProvider(meetingId)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 아직 안건 정리가 없을 때(변환 전/변환 중/실패) 상태에 맞는 안내 + 다음 행동 제시
class _IncompleteNotice extends StatelessWidget {
  final int meetingId;
  final String statusLabel;
  const _IncompleteNotice({required this.meetingId, required this.statusLabel});

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, title, desc, actionLabel) = switch (statusLabel) {
      'processing' => (
          Icons.autorenew,
          const Color(0xFF378ADD),
          '회의록을 변환하고 있어요',
          '음성을 텍스트로 바꾸고 AI가 안건별로 정리하는 중이에요. 잠시만 기다려주세요.',
          '진행 상황 보기',
        ),
      'failed' => (
          Icons.error_outline,
          const Color(0xFFA32D2D),
          '변환에 실패했어요',
          '음성을 회의록으로 정리하는 중 문제가 생겼어요. 다시 시도해보세요.',
          '다시 시도',
        ),
      _ => (
          Icons.hourglass_empty,
          Colors.grey[500]!,
          '아직 변환되지 않았어요',
          '녹음된 음성이 아직 회의록으로 정리되지 않았어요.',
          '지금 변환하기',
        ),
    };

    return Container(
      width: 700,
      padding: const EdgeInsets.all(32),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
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
            style: TextStyle(fontSize: 13, color: Colors.grey[600]),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => context.push('/result/$meetingId'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF378ADD),
              side: const BorderSide(color: Color(0xFF378ADD)),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

class _AgendaCard extends StatelessWidget {
  final AgendaItem item;
  final int meetingId;
  const _AgendaCard({required this.item, required this.meetingId});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 700,
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${item.order}. ${item.agenda}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          // 내용 (자세히)
          if (item.content != null && item.content!.isNotEmpty)
            _TextSection(label: '내용', text: item.content!),
          // 주요 의견들
          if (item.discussions.isNotEmpty)
            _ListSection(
              label: '주요 의견',
              items: item.discussions,
              bullet: '•',
            ),
          // 발언자별 정리 (참석자 이름 기반 추정)
          if (item.speakerPoints.isNotEmpty)
            _ListSection(
              label: '발언자별 정리',
              items: item.speakerPoints,
              icon: Icons.person_outline,
              iconColor: const Color(0xFF7A5AF8),
            ),
          // 결정사항 (강조)
          if (item.decision != null && item.decision!.isNotEmpty)
            _TextSection(
              label: '결정',
              text: item.decision!,
              color: const Color(0xFF378ADD),
              bold: true,
            ),
          // 한 일 (완료)
          if (item.completedItems.isNotEmpty)
            _ListSection(
              label: '한 일',
              items: item.completedItems,
              icon: Icons.check_circle_outline,
              iconColor: const Color(0xFF0F6E56),
            ),
          // 할 일 (체크 가능)
          if (item.actionItems.isNotEmpty && item.itemId != null)
            _ActionChecklist(item: item, meetingId: meetingId),
        ],
      ),
    );
  }
}

// 라벨 + 단락 텍스트
class _TextSection extends StatelessWidget {
  final String label;
  final String text;
  final Color? color;
  final bool bold;
  const _TextSection({
    required this.label,
    required this.text,
    this.color,
    this.bold = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: bold ? 16 : 14,
              height: 1.5,
              fontWeight: bold ? FontWeight.w500 : FontWeight.normal,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }
}

// 라벨 + 불릿/아이콘 리스트
class _ListSection extends StatelessWidget {
  final String label;
  final List<String> items;
  final IconData? icon;
  final Color? iconColor;
  final String? bullet;
  const _ListSection({
    required this.label,
    required this.items,
    this.icon,
    this.iconColor,
    this.bullet,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 8),
          ...items.map(
            (a) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (icon != null)
                    Icon(icon, size: 18, color: iconColor)
                  else
                    Text(
                      bullet ?? '•',
                      style: const TextStyle(fontSize: 14),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      a,
                      style: const TextStyle(fontSize: 14, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// 할 일 체크리스트 (체크 시 서버에 저장, 낙관적 갱신)
class _ActionChecklist extends ConsumerStatefulWidget {
  final AgendaItem item;
  final int meetingId;
  const _ActionChecklist({required this.item, required this.meetingId});

  @override
  ConsumerState<_ActionChecklist> createState() => _ActionChecklistState();
}

class _ActionChecklistState extends ConsumerState<_ActionChecklist> {
  late List<bool> _checked;
  int? _saving;

  @override
  void initState() {
    super.initState();
    final n = widget.item.actionItems.length;
    _checked = List.generate(n, (i) => widget.item.isActionChecked(i));
  }

  @override
  void didUpdateWidget(covariant _ActionChecklist oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 할 일이 삭제되면 actionItems 길이가 바뀐다 — 로컬 체크 상태를 다시 맞춘다
    if (widget.item.actionItems.length != oldWidget.item.actionItems.length) {
      final n = widget.item.actionItems.length;
      _checked = List.generate(n, (i) => widget.item.isActionChecked(i));
    }
  }

  Future<void> _toggle(int index, bool next) async {
    final itemId = widget.item.itemId;
    if (itemId == null) return;
    final prev = _checked[index];
    setState(() {
      _checked[index] = next;
      _saving = index;
    });
    try {
      await ref.read(toggleActionCheckProvider)(itemId, index, next);
    } catch (e) {
      if (mounted) {
        setState(() => _checked[index] = prev);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('저장 실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _saving = null);
    }
  }

  Future<void> _delete(int index) async {
    final itemId = widget.item.itemId;
    if (itemId == null) return;
    await deleteActionItem(context, ref, widget.meetingId, itemId, index);
  }

  @override
  Widget build(BuildContext context) {
    final actions = widget.item.actionItems;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '할 일',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.grey[500],
            ),
          ),
          const SizedBox(height: 4),
          ...List.generate(actions.length, (i) {
            final checked = i < _checked.length && _checked[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: Checkbox(
                      value: checked,
                      onChanged: _saving == i
                          ? null
                          : (v) => _toggle(i, v ?? false),
                      activeColor: const Color(0xFF0F6E56),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        actions[i],
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: checked ? Colors.grey[500] : Colors.black87,
                          decoration:
                              checked ? TextDecoration.lineThrough : null,
                        ),
                      ),
                    ),
                  ),
                  // 필요없거나 다 한 할 일 삭제
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      onPressed: () => _delete(i),
                      icon: const Icon(Icons.close, size: 16),
                      color: Colors.grey[400],
                      tooltip: '삭제',
                      splashRadius: 16,
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _SaveSection extends ConsumerStatefulWidget {
  final int meetingId;
  const _SaveSection({required this.meetingId});

  @override
  ConsumerState<_SaveSection> createState() => _SaveSectionState();
}

class _SaveSectionState extends ConsumerState<_SaveSection> {
  String? _loadingPlatform;

  Future<dynamic> _ensureSaved(String platform) =>
      ref.read(savePlatformProvider)(widget.meetingId, platform);

  Future<void> _open(String url) async {
    if (!await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank')) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('열 수 없습니다')));
      }
    }
  }

  // 미리보기: 회의록 내용을 모달에 렌더링
  Future<void> _preview() async {
    setState(() => _loadingPlatform = '_preview');
    try {
      final dio = ref.read(dioProvider);
      final response = await dio.get(
        '/api/meetings/${widget.meetingId}/preview',
      );
      final markdown = response.data['markdown'] as String? ?? '';

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => Dialog(
          child: Container(
            width: 600,
            constraints: const BoxConstraints(maxHeight: 700),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      '미리보기',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(),
                Flexible(child: Markdown(data: markdown, shrinkWrap: true)),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('미리보기 실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _loadingPlatform = null);
    }
  }

  // 서식 적용 생성: 서식 템플릿 선택 → AI가 그 형식대로 회의록 생성 → 미리보기
  Future<void> _generateWithFormat() async {
    final List<FormatTemplate> templates;
    try {
      templates = await ref.read(formatTemplatesProvider.future);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('서식 목록 로드 실패: ${friendlyError(e)}')));
      }
      return;
    }
    if (!mounted) return;

    if (templates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('먼저 "회의 템플릿 > 서식 템플릿"에서 파일을 올려주세요'),
        ),
      );
      return;
    }

    final selected = await showDialog<FormatTemplate>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('서식 선택'),
        children: templates
            .map(
              (t) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, t),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        size: 18,
                        color: Color(0xFF378ADD),
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(t.name)),
                    ],
                  ),
                ),
              ),
            )
            .toList(),
      ),
    );
    if (selected == null || !mounted) return;

    setState(() => _loadingPlatform = '_format');
    try {
      final markdown = await ref.read(generateFormattedProvider)(
        widget.meetingId,
        selected.formatTemplateId,
      );
      if (!mounted) return;
      if (markdown.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('생성된 내용이 비어있어요')),
        );
        return;
      }
      _showMarkdownDialog('${selected.name} 서식', markdown);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('생성 실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _loadingPlatform = null);
    }
  }

  // 마크다운을 모달로 렌더링 (복사 버튼 포함)
  void _showMarkdownDialog(String title, String markdown) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: Container(
          width: 640,
          constraints: const BoxConstraints(maxHeight: 720),
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: markdown));
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('복사했어요')),
                        );
                      }
                    },
                    icon: const Icon(Icons.copy, size: 16),
                    label: const Text('복사'),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const Divider(),
              Flexible(child: Markdown(data: markdown, shrinkWrap: true)),
            ],
          ),
        ),
      ),
    );
  }

  String _resolveUrl(String platform, dynamic result) {
    switch (platform) {
      case 'pdf':
        return ApiConstants.downloadPdf(widget.meetingId);
      case 'markdown':
        return ApiConstants.downloadMarkdown(widget.meetingId);
      case 'docx':
        return ApiConstants.downloadDocx(widget.meetingId);
      case 'notion':
        return (result as Map?)?['notion_url'] ?? '';
      default:
        return '';
    }
  }

  // 저장 단계 없이 바로 다운로드 URL 열기 (GET이 최신 내용으로 자동 생성)
  Future<void> _downloadDirect(String platform, String url) async {
    setState(() => _loadingPlatform = platform);
    try {
      await _open(url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _loadingPlatform = null);
    }
  }

  // 다운로드: 파일 생성 후 받기 (노션은 열기)
  Future<void> _download(String platform) async {
    setState(() => _loadingPlatform = platform);
    try {
      final result = await _ensureSaved(platform);
      // 노션은 저장 성공 시 URL이 영구 저장됨 → 버튼이 "열기"로 바뀌도록 갱신
      if (platform == 'notion') {
        ref.invalidate(previewProvider(widget.meetingId));
      }
      final url = _resolveUrl(platform, result);
      if (url.isNotEmpty) await _open(url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('실패: ${friendlyError(e)}')));
      }
    } finally {
      if (mounted) setState(() => _loadingPlatform = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 저장된 노션 URL (있으면 "열기", 없으면 "저장") — 새로고침해도 유지
    final String? notionUrl =
        ref.watch(previewProvider(widget.meetingId)).maybeWhen(
      data: (d) {
        final saved = d['saved_platforms'];
        if (saved is Map) {
          final u = saved['notion'];
          if (u is String && u.isNotEmpty) return u;
        }
        return null;
      },
      orElse: () => null,
    );

    return Container(
      width: 700,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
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
              foregroundColor: const Color(0xFF378ADD),
              side: const BorderSide(color: Color(0xFF378ADD)),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          // 서식 적용 생성 — 업로드한 서식 템플릿 형식대로 AI가 회의록 재생성
          OutlinedButton.icon(
            onPressed: _loadingPlatform == '_format' ? null : _generateWithFormat,
            icon: _loadingPlatform == '_format'
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.auto_awesome, size: 18),
            label: const Text('서식 적용 생성'),
            style: OutlinedButton.styleFrom(
              foregroundColor: const Color(0xFF378ADD),
              side: const BorderSide(color: Color(0xFF378ADD)),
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
                onTap: () => _download('markdown'),
              ),
              _DownloadButton(
                label: 'PDF',
                icon: Icons.picture_as_pdf_outlined,
                loading: _loadingPlatform == 'pdf',
                onTap: () => _download('pdf'),
              ),
              _DownloadButton(
                label: 'Word',
                icon: Icons.article_outlined,
                loading: _loadingPlatform == 'docx',
                onTap: () => _download('docx'),
              ),
              _DownloadButton(
                label: '한글(HWP)',
                icon: Icons.translate_outlined,
                loading: _loadingPlatform == 'hwpx',
                onTap: () => _downloadDirect(
                  'hwpx',
                  ApiConstants.downloadHwpx(widget.meetingId),
                ),
              ),
              _DownloadButton(
                label: '노션',
                icon: Icons.web_outlined,
                loading: _loadingPlatform == 'notion',
                buttonText: notionUrl != null ? '열기' : '저장',
                onTap: () {
                  if (notionUrl != null) {
                    _open(notionUrl);
                  } else {
                    _download('notion');
                  }
                },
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
  final String buttonText;

  const _DownloadButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.onTap,
    this.buttonText = '다운로드',
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: ElevatedButton(
        onPressed: loading ? null : onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF378ADD),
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
                  Text(
                    '$label $buttonText',
                    style: const TextStyle(fontSize: 12),
                  ),
                ],
              ),
      ),
    );
  }
}

class _RawTextEditSection extends ConsumerStatefulWidget {
  final int meetingId;
  const _RawTextEditSection({required this.meetingId});

  @override
  ConsumerState<_RawTextEditSection> createState() =>
      _RawTextEditSectionState();
}

class _RawTextEditSectionState extends ConsumerState<_RawTextEditSection> {
  bool _isEditMode = false;
  bool _isSaving = false;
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

  Future<void> _save() async {
    // 빈 텍스트 사전 차단 (서버 왕복 없이 즉시 안내)
    if (_controller.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('내용을 입력해주세요')),
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      await ref.read(updateRawTextProvider)(
        widget.meetingId,
        _controller.text.trim(),
      );
      ref.invalidate(meetingDetailProvider(widget.meetingId));
      if (mounted) {
        setState(() => _isEditMode = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('저장했어요')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('저장 실패: ${friendlyError(e)}')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final meetingAsync = ref.watch(meetingDetailProvider(widget.meetingId));

    return meetingAsync.maybeWhen(
      data: (meeting) {
        final rawText = meeting.rawText ?? '';
        if (rawText.isEmpty) {
          return const SizedBox.shrink();
        }

        if (!_isEditMode && _controller.text.isEmpty) {
          _controller.text = rawText;
        }

        return Container(
          width: 700,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    '음성 원본 텍스트',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  if (!_isEditMode)
                    TextButton.icon(
                      onPressed: () => setState(() => _isEditMode = true),
                      icon: const Icon(Icons.edit, size: 16),
                      label: const Text('수정'),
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
                    Row(
                      children: [
                        ElevatedButton.icon(
                          onPressed: _isSaving ? null : _save,
                          icon: _isSaving
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save, size: 16),
                          label: Text(_isSaving ? '저장 중' : '저장'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF378ADD),
                            foregroundColor: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        OutlinedButton.icon(
                          onPressed: _isSaving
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
              else
                SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Text(
                      rawText,
                      style: const TextStyle(fontSize: 14, height: 1.6),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }
}
