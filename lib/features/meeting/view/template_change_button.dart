// v9 (2026-12-17): 기본·버서커·HWP 양식끼리는 다시 정리하지 않고 바로 바꾼다. 안건 제목이
//   정해진 양식으로(또는 그런 양식에서) 바꿀 때는 원문 대신 정리된 안건을 새 제목에 맞춰 다시 나눈다.
// v8 (2026-12-16): 양식 목록을 앱 색으로 다시 그렸다(어두운 화면에서 글자가 안 보였다).
// v7 (2026-12-16): 새 파일. 정리가 끝난 회의록의 양식을 바꾼다.
//   안건 칸이 달라지면 받아 둔 원문으로 다시 정리한다(받아쓰기는 다시 하지 않는다).
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../processing/ai/prompts.dart';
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
  final items = meeting.agendaItems;
  // 기본·버서커·HWP 양식은 안건을 자유롭게 정리해서, 이들끼리 바꿀 때는 다시 정리하지 않는다.
  final sameKind =
      analysisTitles(choice.sections).isEmpty &&
      analysisTitles(meeting.sectionTitles).isEmpty;
  final regroup =
      !sameKind &&
      !listEquals(choice.sections, meeting.sectionTitles) &&
      items.isNotEmpty;
  final redo =
      !sameKind &&
      !regroup &&
      !listEquals(choice.sections, meeting.sectionTitles) &&
      rawText.isNotEmpty;
  if (regroup || redo) {
    final ok = await showConfirmModal(
      context,
      title: '이 양식에 맞춰 다시 나눌까요?',
      message: regroup
          ? '지금 회의록 내용을 "${choice.name}"의 안건 제목에 맞춰 다시 나눠요. '
                '원문을 처음부터 읽지 않아서 처음 정리보다 빨라요.\n'
                '할 일의 체크 표시는 다시 나누면서 풀려요.'
          : '받아 둔 원문으로 "${choice.name}"에 맞춰 다시 정리해요. 30초~1분쯤 걸려요.',
      confirmLabel: '다시 나누기',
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
  if (!regroup && !redo) {
    messenger.showSnackBar(
      SnackBar(content: Text('양식을 "${choice.name}"(으)로 바꿨어요')),
    );
    return;
  }
  final participants = meeting.participantList.isNotEmpty
      ? meeting.participantList
      : choice.participants;
  final processing = ref.read(processingProvider.notifier);
  if (regroup) {
    processing.regroup(
      meeting.id,
      items,
      choice.sections,
      participants: participants,
    );
  } else {
    processing.reanalyze(
      meeting.id,
      rawText,
      choice.sections,
      participants: participants,
    );
  }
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
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final e in options.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _Option(
              key: ValueKey('template-pick-${e.key}'),
              label: e.value,
              selected: e.key == current,
              onTap: () => Navigator.pop<String>(
                context,
                e.key == current ? null : e.key,
              ),
            ),
          ),
      ],
    ),
    actions: [
      AppModalButton.secondary(
        label: '취소',
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}

/// 양식 한 줄. 지금 양식은 초록 테두리와 체크로 보인다.
class _Option extends StatelessWidget {
  const _Option({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? WorkspaceColors.primarySoft : WorkspaceColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected ? WorkspaceColors.primary : WorkspaceColors.line,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: WorkspaceColors.ink,
                ),
              ),
            ),
            if (selected) ...[
              const SizedBox(width: 8),
              Text(
                '지금 양식',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: WorkspaceColors.primary,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.check_rounded,
                size: 18,
                color: WorkspaceColors.primary,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
