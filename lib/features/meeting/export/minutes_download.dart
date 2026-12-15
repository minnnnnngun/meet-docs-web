import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/error_message.dart';
import '../../../core/utils/web_download.dart';
import '../../template/model/hwp_form.dart';
import '../../template/model/template_model.dart';
import '../../template/provider/template_provider.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import 'berserker_hwp.dart';
import 'hwp_filler.dart';
import 'hwp_info_dialog.dart';
import 'minutes_exporter.dart';

/// hwp: 회의 템플릿의 HWP 양식(없으면 내장 버서커 양식)에 채운 한글 파일.
enum MinutesFormat { markdown, pdf, docx, hwp }

typedef MinutesFile = ({Uint8List bytes, String name, String mimeType});

/// 회의록을 [format] 파일로 만든다(브라우저에서 생성).
/// [template]은 회의를 만든 템플릿. HWP 양식을 올린 템플릿이면 그 양식에 채운다.
Future<MinutesFile> buildMinutesFile(
  Meeting m,
  MinutesFormat format, {
  Template? template,
}) async => switch (format) {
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
    bytes: await fillHwpForm(
      hwpFieldsFor(m, hwpFieldKindsFor(template)),
      form: template != null && template.hasHwpForm ? template.hwpForm : null,
      title: hwpTitle(m),
    ),
    name: MinutesExporter.fileName(m, 'hwp'),
    mimeType: 'application/x-hwp',
  ),
};

/// HWP 칸 설정: 양식을 올린 템플릿이면 그 설정, 아니면 내장 버서커 양식.
Map<String, HwpFieldKind> hwpFieldKindsFor(Template? template) =>
    template != null && template.hasHwpForm
    ? template.hwpFields
    : berserkerHwpFieldKinds;

/// 회의를 만든 사용자 템플릿(내장·기본 양식이거나 지워졌으면 null).
Template? meetingTemplate(WidgetRef ref, Meeting m) {
  final id = m.templateId;
  if (id == null) return null;
  for (final t
      in ref.read(templatesProvider).valueOrNull ?? const <Template>[]) {
    if (t.id == id) return t;
  }
  return null;
}

/// 회의록 파일을 만들어 내려받는다. 실패하면 스낵바로 알린다.
/// HWP는 먼저 앱이 채울 수 없는 칸(장소·진행자·기록자·참석자, 빈칸)을 묻고,
/// 입력한 값을 회의에 저장해 다음에 미리 채운다(저장에 실패해도 내려받기는 한다).
Future<void> downloadMinutes(
  BuildContext context,
  WidgetRef ref,
  Meeting m,
  MinutesFormat format,
) async {
  var meeting = m;
  if (format == MinutesFormat.hwp) {
    final kinds = hwpFieldKindsFor(meetingTemplate(ref, m));
    final answers = await askHwpInfo(context, hwpAskFields(m, kinds));
    if (answers == null || !context.mounted) return;
    meeting = applyHwpAnswers(m, kinds, answers);
    try {
      await ref
          .read(meetingRepositoryProvider)
          .updateHwpInfo(
            m.id,
            place: meeting.place ?? '',
            host: meeting.host ?? '',
            recorder: meeting.recorder ?? '',
            participants: meeting.participants ?? '',
            extra: meeting.hwpExtra,
          );
    } catch (_) {}
  }
  if (!context.mounted) return;
  try {
    final f = await buildMinutesFile(
      meeting,
      format,
      template: meetingTemplate(ref, meeting),
    );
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
class MinutesDownloadButtons extends ConsumerStatefulWidget {
  const MinutesDownloadButtons({super.key, required this.meeting});

  final Meeting meeting;

  @override
  ConsumerState<MinutesDownloadButtons> createState() =>
      _MinutesDownloadButtonsState();
}

class _MinutesDownloadButtonsState
    extends ConsumerState<MinutesDownloadButtons> {
  MinutesFormat? _busy;

  Future<void> _download(MinutesFormat format) async {
    setState(() => _busy = format);
    await downloadMinutes(context, ref, widget.meeting, format);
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
