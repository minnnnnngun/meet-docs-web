part of 'detail_screen.dart';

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
            sizedImageBuilder: blockedMarkdownImage,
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
    await downloadMinutes(
      context,
      widget.meeting,
      format,
      template: meetingTemplate(ref, widget.meeting),
    );
    if (mounted) setState(() => _loadingPlatform = null);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: WorkspaceColors.surface,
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
              side: BorderSide(color: WorkspaceColors.line),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            '복사·다운로드',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _DownloadButton(
                label: '복사',
                icon: Icons.copy_outlined,
                loading: false,
                onTap: () => copyMinutes(context, widget.meeting),
              ),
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
              _DownloadButton(
                label: '한글(HWP)',
                icon: Icons.grid_on_outlined,
                loading: _loadingPlatform == 'hwp',
                onTap: () => _downloadFile(MinutesFormat.hwp, 'hwp'),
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
