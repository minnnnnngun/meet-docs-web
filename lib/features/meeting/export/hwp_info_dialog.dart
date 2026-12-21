// v11 (2026-12-21): AI가 쓴 칸은 여러 줄로 보여 주고 고칠 수 있다.
import 'package:flutter/material.dart';

import '../../../shared/widgets/app_modal.dart';
import '../../template/model/hwp_form.dart';

typedef HwpAskField = ({String label, HwpFieldKind kind, String value});

/// 글이 길어질 수 있는 칸(여러 줄로 입력받는다).
const _multiline = {
  HwpFieldKind.none,
  HwpFieldKind.ai,
  HwpFieldKind.agenda,
  HwpFieldKind.content,
  HwpFieldKind.summary,
  HwpFieldKind.decisions,
  HwpFieldKind.notice,
};

/// HWP로 내려받기 전에 앱이 채울 수 없는 칸을 사용자에게 묻는다.
/// [fields]의 지금 값을 미리 채운다. 칸 이름 → 입력한 글, 취소하면 null.
Future<Map<String, String>?> askHwpInfo(
  BuildContext context,
  List<HwpAskField> fields,
) => showAppModal<Map<String, String>>(
  context: context,
  builder: (_) => _HwpInfoDialog(fields: fields),
);

class _HwpInfoDialog extends StatefulWidget {
  const _HwpInfoDialog({required this.fields});

  final List<HwpAskField> fields;

  @override
  State<_HwpInfoDialog> createState() => _HwpInfoDialogState();
}

class _HwpInfoDialogState extends State<_HwpInfoDialog> {
  late final _controllers = [
    for (final f in widget.fields) TextEditingController(text: f.value),
  ];

  @override
  void dispose() {
    for (final c in _controllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() => Navigator.pop<Map<String, String>>(context, {
    for (final (i, f) in widget.fields.indexed)
      f.label: _controllers[i].text.trim(),
  });

  String _hint(HwpFieldKind kind) => switch (kind) {
    HwpFieldKind.place => '예: 3층 회의실',
    HwpFieldKind.host => '예: 홍길동',
    HwpFieldKind.recorder => '예: 김철수',
    HwpFieldKind.participants => '쉼표로 구분 (예: 홍길동, 김철수)',
    HwpFieldKind.ai => 'AI가 쓸 내용을 찾지 못했어요. 직접 적거나 비워 두세요',
    _ => '비워 두면 빈칸으로 나가요',
  };

  @override
  Widget build(BuildContext context) => AppModal(
    title: '한글(HWP)로 내려받기',
    subtitle: '앱이 채울 수 없는 칸이에요. 적어 두면 이 회의에 저장돼요.',
    icon: Icons.grid_on_outlined,
    width: 520,
    maxHeight: 720,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, f) in widget.fields.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppModalLabel(f.label, optional: true),
                const SizedBox(height: 6),
                TextField(
                  key: ValueKey('hwp-info-${f.label}'),
                  controller: _controllers[i],
                  autofocus: i == 0,
                  minLines: 1,
                  maxLines: _multiline.contains(f.kind) ? 4 : 1,
                  style: const TextStyle(fontSize: 14),
                  decoration: appModalField(hintText: _hint(f.kind)),
                ),
              ],
            ),
          ),
      ],
    ),
    actions: [
      AppModalButton.secondary(
        label: '취소',
        onPressed: () => Navigator.pop(context),
      ),
      AppModalButton(label: '내려받기', onPressed: _submit),
    ],
  );
}
