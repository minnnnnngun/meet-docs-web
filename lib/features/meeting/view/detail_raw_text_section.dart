part of 'detail_screen.dart';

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
                // 저장은 끝났고 이 탭에서 원문 재정리가 진행되는 동안 표시.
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
