import 'package:flutter/material.dart';
import 'app_modal.dart';

// 음성을 회의록으로 변환하기 직전에 회의록 제목과 음성 이름을 함께 정하는 모달.
class UploadTitles {
  final String meetingTitle;
  final String audioName;
  const UploadTitles(this.meetingTitle, this.audioName);
}

Future<UploadTitles?> showUploadTitleDialog(
  BuildContext context, {
  required String initialValue,
}) {
  return showAppModal<UploadTitles>(
    context: context,
    builder: (_) => _UploadTitleModal(initialValue: initialValue),
  );
}

class _UploadTitleModal extends StatefulWidget {
  final String initialValue;

  const _UploadTitleModal({required this.initialValue});

  @override
  State<_UploadTitleModal> createState() => _UploadTitleModalState();
}

class _UploadTitleModalState extends State<_UploadTitleModal> {
  late final TextEditingController _titleController = TextEditingController(
    text: widget.initialValue,
  );
  late final TextEditingController _audioController = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _titleController.dispose();
    _audioController.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      Navigator.pop(context);
      return;
    }
    final audioName = _audioController.text.trim();
    Navigator.pop(
      context,
      UploadTitles(title, audioName.isEmpty ? title : audioName),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppModalSubmitOnEnter(
      onSubmit: _submit,
      child: AppModal(
        title: '제목 정하기',
        subtitle: '변환을 시작하기 전에 회의록과 음성에 붙일 이름을 정해주세요.',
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
            const SizedBox(height: 18),
            const AppModalLabel('음성 이름'),
            const SizedBox(height: 8),
            TextField(
              controller: _audioController,
              style: const TextStyle(fontSize: 14),
              decoration: appModalField(hintText: '비워두면 회의록 제목과 같아져요'),
            ),
          ],
        ),
        actions: [
          AppModalButton.secondary(
            label: '취소',
            onPressed: () => Navigator.pop(context),
          ),
          AppModalButton(
            label: '시작',
            icon: Icons.play_arrow_rounded,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
