// v7 (2026-12-16): 새 파일. 정리가 끝난 회의록의 양식을 바꾼다.
//   안건 칸이 달라지면 받아 둔 원문으로 다시 정리한다(받아쓰기는 다시 하지 않는다).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../processing/processing_provider.dart';
import '../../template/model/template_choice.dart';
import '../../template/model/template_model.dart';
import '../../template/provider/template_provider.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';

/// 지금 회의에 쓰인 양식 id(''은 기본 양식).
String currentTemplateId(Meeting m) {
  if (m.sectionTitles.contains(berserkerFormMarker) &&
      (m.templateId == null || m.templateId!.isEmpty)) {
    return berserkerTemplateId;
  }
  return m.templateId ?? '';
}

class TemplateChangeButton extends ConsumerWidget {
  const TemplateChangeButton({super.key, required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final templates = ref.watch(templatesProvider).valueOrNull ?? const [];
    final name =
        templateOptions(templates)[currentTemplateId(meeting)] ??
        defaultMeetingTemplateName;
    return OutlinedButton.icon(
      key: const ValueKey('template-change'),
      onPressed: () => changeMeetingTemplate(context, ref, meeting),
      icon: const Icon(Icons.dashboard_customize_outlined, size: 18),
      label: Text('양식: $name'),
    );
  }
}

/// 양식을 골라 회의에 적용한다. 안건 칸이 바뀌면 원문으로 다시 정리하고 진행 화면으로 간다.
Future<void> changeMeetingTemplate(
  BuildContext context,
  WidgetRef ref,
  Meeting meeting,
) async {
  final templates = ref.read(templatesProvider).valueOrNull ?? const [];
  final picked = await showAppModal<String>(
    context: context,
    builder: (_) => _TemplatePickDialog(
      options: templateOptions(templates),
      current: currentTemplateId(meeting),
    ),
  );
  if (picked == null || !context.mounted) return;
  final choice = templateChoice(picked, templates);
  if (choice == null) return;

  final rawText = meeting.rawText?.trim() ?? '';
  final redo =
      !listEquals(choice.sections, meeting.sectionTitles) && rawText.isNotEmpty;
  if (redo) {
    final ok = await showConfirmModal(
      context,
      title: '이 양식으로 다시 정리할까요?',
      message:
          '받아 둔 원문으로 "${choice.name}"에 맞춰 다시 정리해요. 30초~1분쯤 걸려요.\n'
          '회의록에서 직접 고친 내용은 새 정리로 바뀌어요.',
      confirmLabel: '다시 정리',
      icon: Icons.auto_awesome_outlined,
    );
    if (!ok || !context.mounted) return;
  }

  final messenger = ScaffoldMessenger.of(context);
  try {
    final t = choice.template;
    await ref
        .read(meetingRepositoryProvider)
        .applyTemplate(
          meeting,
          templateId: choice.id,
          sectionTitles: choice.sections,
          participants: choice.participants,
          place: t?.place,
          host: t?.host,
          recorder: t?.recorder,
        );
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text('양식을 바꾸지 못했어요: ${friendlyError(e)}')),
    );
    return;
  }
  if (!redo) {
    messenger.showSnackBar(
      SnackBar(content: Text('양식을 "${choice.name}"(으)로 바꿨어요')),
    );
    return;
  }
  final participants = meeting.participantList.isNotEmpty
      ? meeting.participantList
      : choice.participants;
  ref
      .read(processingProvider.notifier)
      .reanalyze(
        meeting.id,
        rawText,
        choice.sections,
        participants: participants,
      );
  if (context.mounted) context.go('/result/${meeting.id}');
}

class _TemplatePickDialog extends StatelessWidget {
  const _TemplatePickDialog({required this.options, required this.current});

  final Map<String, String> options;
  final String current;

  @override
  Widget build(BuildContext context) => AppModal(
    title: '양식 바꾸기',
    subtitle: '안건 칸이 다른 양식을 고르면 받아 둔 원문으로 다시 정리해요.',
    icon: Icons.dashboard_customize_outlined,
    width: 460,
    content: Material(
      type: MaterialType.transparency,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final e in options.entries)
            ListTile(
              key: ValueKey('template-pick-${e.key}'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              title: Text(
                e.value,
                style: TextStyle(
                  fontWeight: e.key == current
                      ? FontWeight.w700
                      : FontWeight.w500,
                ),
              ),
              trailing: e.key == current
                  ? Icon(Icons.check_rounded, color: WorkspaceColors.primary)
                  : null,
              onTap: () => Navigator.pop<String>(
                context,
                e.key == current ? null : e.key,
              ),
            ),
        ],
      ),
    ),
    actions: [
      AppModalButton.secondary(
        label: '취소',
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}
