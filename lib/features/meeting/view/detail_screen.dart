// v7 (2026-12-16): 정리가 끝난 회의록에서 양식을 바꿀 수 있다(TemplateChangeButton).
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/clock_provider.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../shared/widgets/app_modal.dart';
import '../../../shared/widgets/safe_markdown.dart';
import '../meeting_actions.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import '../../processing/processing_provider.dart';
import '../export/hwp_filler.dart';
import '../export/minutes_download.dart';
import '../export/minutes_exporter.dart';
import 'fixed_meeting_minutes.dart';
import 'template_change_button.dart';

part 'detail_incomplete_notice.dart';
part 'detail_save_section.dart';
part 'detail_raw_text_section.dart';

class DetailScreen extends ConsumerWidget {
  final String meetingId;
  const DetailScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));
    warmUpHwp(); // HWP 다운로드를 바로 할 수 있게 엔진을 미리 받아 둔다.

    final textTheme = Theme.of(context).textTheme;
    return WorkspaceScaffold(
      title: '회의록 상세',
      body: meetingAsync.when(
        data: (meeting) => SingleChildScrollView(
          child: WorkspacePage(
            maxWidth: 940,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      context.canPop() ? context.pop() : context.go('/'),
                  icon: const Icon(Icons.arrow_back, size: 18),
                  label: const Text('돌아가기'),
                ),
                const SizedBox(height: 12),
                Text(meeting.title, style: textTheme.headlineMedium),
                const SizedBox(height: 8),
                Text(
                  meeting.formattedDate,
                  style: TextStyle(color: WorkspaceColors.muted),
                ),
                if ([
                      processingTimeLabel(meeting.timings),
                      processingInfoLabel(meeting.processing),
                    ].nonNulls.join(' · ')
                    case final label when label.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      label,
                      key: const ValueKey('processing-time'),
                      style: TextStyle(
                        fontSize: 12,
                        color: WorkspaceColors.muted,
                      ),
                    ),
                  ),
                if (meeting.participants != null &&
                    meeting.participants!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '참석자: ${meeting.participants}',
                      style: TextStyle(color: WorkspaceColors.muted),
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    MeetingStatusBadge(meeting, fontSize: 12),
                    OutlinedButton.icon(
                      onPressed: () =>
                          renameMeeting(context, ref, meetingId, meeting.title),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('제목 변경'),
                    ),
                    if (meeting.status == MeetingStatus.completed)
                      OutlinedButton(
                        onPressed: () => context.go('/edit/$meetingId'),
                        child: const Text('회의록 내용 수정'),
                      ),
                    if (meeting.status == MeetingStatus.completed)
                      TemplateChangeButton(meeting: meeting),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/transcript/$meetingId'),
                      icon: const Icon(Icons.article_outlined, size: 18),
                      label: const Text('원문 보기'),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                if (meeting.status == MeetingStatus.completed ||
                    meeting.agendaItems.isNotEmpty)
                  FixedMeetingMinutes(
                    items: meeting.agendaItems,
                    sectionTitles: meeting.sectionTitles,
                  )
                else
                  _IncompleteNotice(
                    meeting: meeting,
                    stalled:
                        !ref.watch(processingProvider).contains(meeting.id) &&
                        meeting.isStalled(nowFrom(ref)),
                  ),
                const SizedBox(height: 16),
                _RawTextEditSection(meeting: meeting),
                const SizedBox(height: 16),
                _SaveSection(meeting: meeting),
              ],
            ),
          ),
        ),
        loading: () => const DetailSkeleton(),
        error: (e, _) => ErrorRetryView(
          error: e,
          onRetry: () => ref.invalidate(meetingDetailProvider(meetingId)),
        ),
      ),
    );
  }
}

// 아직 안건 정리가 없을 때(처리 중/실패/중단) 상태에 맞는 안내 + 다음 행동 제시
