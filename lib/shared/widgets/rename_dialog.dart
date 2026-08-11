import 'package:flutter/material.dart';
import 'app_modal.dart';

// 이름 변경용 텍스트 입력 모달. 취소/빈 값이면 null 반환.
Future<String?> showRenameDialog(
  BuildContext context, {
  required String title,
  required String initialValue,
}) async {
  final result = await showAppModal<String>(
    context: context,
    builder: (_) => _RenameModal(title: title, initialValue: initialValue),
  );
  final trimmed = result?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

class _RenameModal extends StatefulWidget {
  final String title;
  final String initialValue;

  const _RenameModal({required this.title, required this.initialValue});

  @override
  State<_RenameModal> createState() => _RenameModalState();
}

class _RenameModalState extends State<_RenameModal> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AppModal(
      title: widget.title,
      icon: Icons.drive_file_rename_outline_rounded,
      width: 420,
      content: TextField(
        controller: _controller,
        autofocus: true,
        style: const TextStyle(fontSize: 14),
        decoration: appModalField(hintText: '새 이름을 입력하세요'),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        AppModalButton.secondary(
          label: '취소',
          onPressed: () => Navigator.pop(context),
        ),
        AppModalButton(label: '저장', onPressed: _submit),
      ],
    );
  }
}
