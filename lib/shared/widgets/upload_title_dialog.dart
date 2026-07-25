import 'package:flutter/material.dart';

// 음성을 회의록으로 변환하기 직전에 회의록 제목과 음성 이름을 함께 정하는 다이얼로그.
class UploadTitles {
  final String meetingTitle;
  final String audioName;
  const UploadTitles(this.meetingTitle, this.audioName);
}

Future<UploadTitles?> showUploadTitleDialog(
  BuildContext context, {
  required String initialValue,
}) async {
  final titleController = TextEditingController(text: initialValue);
  final audioController = TextEditingController(text: initialValue);

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('제목 정하기'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '회의록 제목',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: titleController,
            autofocus: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          const Text(
            '음성 이름',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: audioController,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text('시작'),
        ),
      ],
    ),
  );
  if (confirmed != true) return null;

  final title = titleController.text.trim();
  if (title.isEmpty) return null;
  final audioName = audioController.text.trim();
  return UploadTitles(title, audioName.isEmpty ? title : audioName);
}
