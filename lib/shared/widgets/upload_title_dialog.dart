import 'package:flutter/material.dart';
import 'app_modal.dart';

// 음성을 회의록으로 변환하기 직전에 회의록 제목을 정하는 모달. 제목을 돌려준다.
Future<String?> showUploadTitleDialog(
  BuildContext context, {
  required String initialValue,
  required String templateName,
}) {
  return showAppModal<String>(
    context: context,
    builder: (_) => _UploadTitleModal(
      initialValue: initialValue,
      templateName: templateName,
    ),
  );
}

class _UploadTitleModal extends StatefulWidget {
  final String initialValue;
  final String templateName;

  const _UploadTitleModal({
    required this.initialValue,
    required this.templateName,
  });

  @override
  State<_UploadTitleModal> createState() => _UploadTitleModalState();
}

class _UploadTitleModalState extends State<_UploadTitleModal> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      Navigator.pop(context);
      return;
    }
    Navigator.pop(context, title);
  }

  @override
  Widget build(BuildContext context) {
    return AppModalSubmitOnEnter(
      onSubmit: _submit,
      child: AppModal(
        title: '제목 정하기',
        subtitle: '선택한 양식 · ${widget.templateName}',
        icon: Icons.edit_note_rounded,
        width: 460,
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppModalLabel('회의록 제목'),
            const SizedBox(height: 8),
            TextField(
              controller: _titleController,
              autofocus: true,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(hintText: '예) 주간 스프린트 회의'),
            ),
            const SizedBox(height: 12),
            const Text(
              '처리가 끝날 때까지 이 탭을 닫지 마세요. 음성 파일은 저장되지 않습니다.',
              style: TextStyle(fontSize: 12, height: 1.5),
            ),
          ],
        ),
        actions: [
          AppModalButton.secondary(
            label: '취소',
            onPressed: () => Navigator.pop(context),
          ),
          AppModalButton(
            label: '변환 시작',
            icon: Icons.play_arrow_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
