// v13 (2026-12-21): 템플릿에 미리 적어 둔 '직접 적기' 칸 글을 HWP 받을 때 채운다.
// v11 (2026-12-21): HWP를 받을 때 "AI가 칸 이름에 맞게 작성" 칸을 AI가 먼저 채우고, 묻는 창에서 확인·수정한다.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/error_message.dart';
import '../../../core/utils/web_download.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../template/model/hwp_form.dart';
import '../../template/model/template_model.dart';
import '../../template/provider/template_provider.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import 'berserker_hwp.dart';
import 'hwp_filler.dart';
import 'hwp_ai_fields.dart';
import 'hwp_info_dialog.dart';
import '../../processing/processing_provider.dart';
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
    final template = meetingTemplate(ref, m);
    final kinds = hwpFieldKindsFor(template);
    // 템플릿에 미리 적어 둔 '직접 적기' 칸 글(회의에 적은 글이 있으면 그걸 쓴다).
    if (template != null && template.hwpDefaults.isNotEmpty) {
      meeting = meeting.copyWith(
        hwpExtra: {
          ...template.hwpDefaults,
          for (final e in meeting.hwpExtra.entries)
            if (e.value.trim().isNotEmpty) e.key: e.value,
        },
      );
    }
    // "AI가 칸 이름에 맞게 작성" 칸은 AI 초안을 먼저 쓰고, 묻는 창에서 확인·수정한다.
    if (aiFieldsToWrite(meeting, kinds).isNotEmpty &&
        meeting.agendaItems.isNotEmpty) {
      final writer = ref.read(jsonWriterProvider);
      final drafted = await showBusyWhile(
        context,
        'AI가 양식 칸을 채우고 있어요',
        () => withAiHwpFields(meeting, kinds, writer),
      );
      if (!context.mounted) return;
      if (drafted == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('AI가 칸을 채우지 못했어요. 직접 적어 주세요.')),
        );
      }
      meeting = drafted ?? meeting;
    }
    final answers = await askHwpInfo(context, hwpAskFields(meeting, kinds));
    if (answers == null || !context.mounted) return;
    meeting = applyHwpAnswers(meeting, kinds, answers);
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

/// [job]이 끝날 때까지 기다리는 창을 띄운다. 실패하면 null.
Future<T?> showBusyWhile<T>(
  BuildContext context,
  String message,
  Future<T> Function() job,
) async {
  final nav = Navigator.of(context);
  var open = true;
  showAppModal<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => AppModal(
      title: message,
      subtitle: '정리된 회의록을 읽고 칸 이름에 맞는 내용을 골라 써요. 몇 초 걸려요.',
      icon: Icons.auto_awesome_outlined,
      showCloseButton: false,
      content: const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      ),
    ),
  ).whenComplete(() => open = false);
  try {
    return await job();
  } catch (e) {
    debugPrint('$message 실패: $e');
    return null;
  } finally {
    if (open) nav.pop();
  }
}
