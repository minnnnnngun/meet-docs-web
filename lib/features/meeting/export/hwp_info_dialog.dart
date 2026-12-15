import 'package:flutter/material.dart';

import '../../../shared/widgets/app_modal.dart';
import '../model/meeting_model.dart';

typedef HwpInfo = ({
  String place,
  String host,
  String recorder,
  String participants,
});

/// HWP로 내려받기 전에 녹음으로는 알 수 없는 칸(장소·진행자·기록자·참석자)을 묻는다.
/// 회의에 저장된 값을 미리 채운다. 취소하면 null.
Future<HwpInfo?> askHwpInfo(BuildContext context, Meeting m) =>
    showAppModal<HwpInfo>(
      context: context,
      builder: (_) => _HwpInfoDialog(meeting: m),
    );

class _HwpInfoDialog extends StatefulWidget {
  const _HwpInfoDialog({required this.meeting});

  final Meeting meeting;

  @override
  State<_HwpInfoDialog> createState() => _HwpInfoDialogState();
}

class _HwpInfoDialogState extends State<_HwpInfoDialog> {
  late final _place = TextEditingController(text: widget.meeting.place);
  late final _host = TextEditingController(text: widget.meeting.host);
  late final _recorder = TextEditingController(text: widget.meeting.recorder);
  late final _participants = TextEditingController(
    text: widget.meeting.participantList.join(', '),
  );

  @override
  void dispose() {
    for (final c in [_place, _host, _recorder, _participants]) {
      c.dispose();
    }
    super.dispose();
  }

  void _submit() => Navigator.pop<HwpInfo>(context, (
    place: _place.text.trim(),
    host: _host.text.trim(),
    recorder: _recorder.text.trim(),
    participants: _participants.text
        .split(',')
        .map((p) => p.trim())
        .where((p) => p.isNotEmpty)
        .join(', '),
  ));

  Widget _field(
    String label,
    TextEditingController c,
    String hint, {
    bool autofocus = false,
    bool last = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppModalLabel(label, optional: true),
        const SizedBox(height: 6),
        TextField(
          key: ValueKey('hwp-info-$label'),
          controller: c,
          autofocus: autofocus,
          style: const TextStyle(fontSize: 14),
          decoration: appModalField(hintText: hint),
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => _submit() : null,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => AppModal(
    title: '한글(HWP)로 내려받기',
    subtitle: '녹음으로는 알 수 없는 칸이에요. 비워 두면 빈칸으로 나가요.',
    icon: Icons.grid_on_outlined,
    width: 480,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _field('장소', _place, '예: 3층 회의실', autofocus: true),
        _field('진행자', _host, '예: 홍길동'),
        _field('기록자', _recorder, '예: 김철수'),
        _field('참석자', _participants, '쉼표로 구분 (예: 홍길동, 김철수)', last: true),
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
