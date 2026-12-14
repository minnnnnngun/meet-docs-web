import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/error_message.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../../core/utils/clock_provider.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../processing/processing_provider.dart';
import '../export/minutes_download.dart';
import '../model/meeting_model.dart';
import '../provider/meeting_provider.dart';
import 'fixed_meeting_minutes.dart';

/// 변환 진행 상황과 결과. 상태는 Firestore 회의 문서를 그대로 따른다.
class ResultScreen extends ConsumerWidget {
  final String meetingId;
  const ResultScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));
    final runningHere = ref.watch(processingProvider).contains(meetingId);
    final now = nowFrom(ref);

    return WorkspaceScaffold(
      title: '회의록 변환',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 880,
          child: meetingAsync.when(
            data: (meeting) {
              final hasRawText = meeting.rawText?.trim().isNotEmpty == true;
              void retryAnalyze() => ref
                  .read(processingProvider.notifier)
                  .reanalyze(
                    meeting.id,
                    meeting.rawText!,
                    meeting.sectionTitles,
                    participants: meeting.participantList,
                  );
              final cached =
                  ref.watch(hasCachedAudioProvider(meeting.id)).valueOrNull ==
                  true;
              void retryAudio() => ref
                  .read(processingProvider.notifier)
                  .retryWithCachedAudio(meeting);
              if (!runningHere && meeting.isStalled(now)) {
                return _ErrorCard(
                  title: '처리가 중단되었습니다',
                  message: cached
                      ? '처리가 중단되었습니다. 이 브라우저에 남아 있는 음성으로 다시 처리할 수 있습니다.'
                      : hasRawText
                      ? '처리가 중단되었습니다. 받아쓴 원문으로 다시 정리할 수 있습니다.'
                      : '처리가 중단되었습니다. 음성 파일을 다시 올려 주세요.',
                  retryAnalyze: hasRawText ? retryAnalyze : null,
                  retryAudio: cached ? retryAudio : null,
                );
              }
              return switch (meeting.status) {
                MeetingStatus.transcribing ||
                MeetingStatus.analyzing => _Processing(meeting: meeting),
                MeetingStatus.failed => _ErrorCard(
                  title: '처리 중 오류가 발생했어요',
                  message: meeting.error ?? '처리 중 오류가 발생했습니다.',
                  retryAnalyze: hasRawText ? retryAnalyze : null,
                  retryAudio: cached ? retryAudio : null,
                ),
                MeetingStatus.completed => _Result(meeting: meeting),
              };
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('오류: ${friendlyError(e)}'),
          ),
        ),
      ),
    );
  }
}

class _Processing extends StatelessWidget {
  const _Processing({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final progress = meeting.progress;
    final transcribeLabel = progress == null || progress.total <= 1
        ? '음성 변환 중'
        : '음성 변환 중 (${progress.done}/${progress.total})';
    final step = meeting.status == MeetingStatus.transcribing ? 0 : 1;
    final steps = [transcribeLabel, 'AI 정리 중'];
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('회의록을 만들고 있어요', style: textTheme.headlineMedium),
        const SizedBox(height: 8),
        const Text(
          '처리가 끝날 때까지 이 탭을 닫지 마세요. 다른 메뉴로 이동하는 것은 괜찮습니다.',
          style: TextStyle(color: WorkspaceColors.muted),
        ),
        const SizedBox(height: 24),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                for (final (index, label) in steps.indexed)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        if (step > index)
                          const Icon(
                            Icons.check_circle,
                            size: 20,
                            color: WorkspaceColors.primaryDeep,
                          )
                        else if (step == index)
                          const SizedBox.square(
                            dimension: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              semanticsLabel: '진행 중',
                            ),
                          )
                        else
                          const Icon(
                            Icons.radio_button_unchecked,
                            size: 20,
                            color: WorkspaceColors.muted,
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            label,
                            style: TextStyle(
                              fontWeight: step == index
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: step < index
                                  ? WorkspaceColors.muted
                                  : WorkspaceColors.ink,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.title,
    required this.message,
    this.retryAnalyze,
    this.retryAudio,
  });

  final String title;
  final String message;
  final VoidCallback? retryAnalyze;

  /// 이 브라우저에 보관된 음성으로 다시 처리(파일을 다시 올리지 않음).
  final VoidCallback? retryAudio;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.error_outline, size: 36, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(title, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(message, style: const TextStyle(color: WorkspaceColors.muted)),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: [
                if (retryAudio != null)
                  FilledButton.icon(
                    onPressed: retryAudio,
                    icon: const Icon(Icons.replay),
                    label: const Text('음성으로 다시 처리'),
                  ),
                if (retryAnalyze != null)
                  OutlinedButton(
                    onPressed: retryAnalyze,
                    child: const Text('원문으로 다시 정리'),
                  ),
                if (retryAudio == null)
                  FilledButton(
                    onPressed: () => context.go('/'),
                    child: const Text('다른 파일 선택'),
                  )
                else
                  OutlinedButton(
                    onPressed: () => context.go('/'),
                    child: const Text('다른 파일 선택'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(
              Icons.check_circle,
              color: WorkspaceColors.primaryDeep,
              size: 26,
            ),
            const SizedBox(width: 10),
            Expanded(child: Text('회의록 생성 완료', style: textTheme.headlineMedium)),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '${meeting.title} · ${meeting.formattedDate}',
          style: const TextStyle(color: WorkspaceColors.muted),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 10,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: () => context.go('/detail/${meeting.id}'),
              icon: const Icon(Icons.article_outlined),
              label: const Text('회의록 보기'),
            ),
            MinutesDownloadButtons(meeting: meeting),
            TextButton(
              onPressed: () => context.go('/'),
              child: const Text('홈으로'),
            ),
          ],
        ),
        const SizedBox(height: 24),
        FixedMeetingMinutes(
          items: meeting.agendaItems,
          sectionTitles: meeting.sectionTitles,
        ),
      ],
    );
  }
}
