import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../core/network/error_message.dart';
import '../../../core/utils/web_download.dart';
import '../model/meeting_model.dart';
import 'minutes_exporter.dart';

enum MinutesFormat { markdown, pdf, docx }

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

/// Markdown·PDF 내려받기 버튼 한 쌍.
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
      _button(MinutesFormat.markdown, Icons.description_outlined, 'Markdown'),
      _button(MinutesFormat.pdf, Icons.picture_as_pdf_outlined, 'PDF'),
    ],
  );
}
