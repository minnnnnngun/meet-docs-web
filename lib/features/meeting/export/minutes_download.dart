import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/error_message.dart';
import '../../../core/utils/web_download.dart';
import '../model/meeting_model.dart';
import 'berserker_hwp.dart';
import 'hwp_filler.dart';
import 'minutes_exporter.dart';

/// hwp: 버서커 회의록 HWP 양식에 채운 한글 파일.
enum MinutesFormat { markdown, pdf, docx, hwp }

typedef MinutesFile = ({Uint8List bytes, String name, String mimeType});

/// 회의록을 [format] 파일로 만든다(브라우저에서 생성).
Future<MinutesFile> buildMinutesFile(
  Meeting m,
  MinutesFormat format,
) async => switch (format) {
  MinutesFormat.markdown => (
    bytes: Uint8List.fromList(utf8.encode(MinutesExporter.toMarkdown(m))),
    name: MinutesExporter.fileName(m, 'md'),
    mimeType: 'text/markdown; charset=utf-8',
  ),
  MinutesFormat.pdf => (
    bytes: await MinutesExporter.toPdf(m),
    name: MinutesExporter.fileName(m, 'pdf'),
    mimeType: 'application/pdf',
  ),
  MinutesFormat.docx => (
    bytes: MinutesExporter.toDocx(m),
    name: MinutesExporter.fileName(m, 'docx'),
    mimeType:
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  ),
  MinutesFormat.hwp => (
    bytes: await fillHwpForm(berserkerHwpFields(m)),
    name: MinutesExporter.fileName(m, 'hwp'),
    mimeType: 'application/x-hwp',
  ),
};

/// 회의록 파일을 만들어 내려받는다. 실패하면 스낵바로 알린다.
Future<void> downloadMinutes(
  BuildContext context,
  Meeting m,
  MinutesFormat format,
) async {
  try {
    final f = await buildMinutesFile(m, format);
    downloadBytes(f.bytes, f.name, mimeType: f.mimeType);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('다운로드 실패: ${friendlyError(e)}')));
    }
  }
}

/// 회의록 마크다운을 클립보드에 복사한다. 노션에 붙여 넣으면 서식이 살아나고
/// 슬랙·메신저에도 그대로 붙여 넣을 수 있다.
Future<void> copyMinutes(BuildContext context, Meeting m) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await Clipboard.setData(ClipboardData(text: MinutesExporter.toMarkdown(m)));
    messenger.showSnackBar(
      const SnackBar(content: Text('회의록을 복사했습니다. 노션·슬랙에 붙여 넣으세요.')),
    );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('복사 실패: ${friendlyError(e)}')),
    );
  }
}

/// 복사·Markdown·PDF·HWP 버튼.
class MinutesDownloadButtons extends StatefulWidget {
  const MinutesDownloadButtons({super.key, required this.meeting});

  final Meeting meeting;

  @override
  State<MinutesDownloadButtons> createState() => _MinutesDownloadButtonsState();
}

class _MinutesDownloadButtonsState extends State<MinutesDownloadButtons> {
  MinutesFormat? _busy;

  Future<void> _download(MinutesFormat format) async {
    setState(() => _busy = format);
    await downloadMinutes(context, widget.meeting, format);
    if (mounted) setState(() => _busy = null);
  }

  Widget _button(MinutesFormat format, IconData icon, String label) =>
      OutlinedButton.icon(
        onPressed: _busy == null ? () => _download(format) : null,
        icon: _busy == format
            ? const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 18),
        label: Text(label),
      );

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 8,
    children: [
      OutlinedButton.icon(
        onPressed: () => copyMinutes(context, widget.meeting),
        icon: const Icon(Icons.copy_outlined, size: 18),
        label: const Text('복사'),
      ),
      _button(MinutesFormat.markdown, Icons.description_outlined, 'Markdown'),
      _button(MinutesFormat.pdf, Icons.picture_as_pdf_outlined, 'PDF'),
      _button(MinutesFormat.hwp, Icons.grid_on_outlined, 'HWP'),
    ],
  );
}
