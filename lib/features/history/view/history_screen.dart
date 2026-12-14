import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shared/widgets/sidebar.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/status_badge.dart';
import '../../../core/theme/workspace_theme.dart';
import '../../meeting/meeting_actions.dart';
import '../../meeting/model/meeting_model.dart';
import '../../meeting/provider/meeting_provider.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingsAsync = ref.watch(meetingsProvider);
    final textTheme = Theme.of(context).textTheme;

    return WorkspaceScaffold(
      title: '회의록 기록',
      body: SingleChildScrollView(
        child: WorkspacePage(
          maxWidth: 960,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '회의록 기록',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '지난 회의의 안건과 결론을 찾아보세요.',
                style: textTheme.bodyMedium?.copyWith(
                  color: WorkspaceColors.muted,
                ),
              ),
              const SizedBox(height: 28),
              meetingsAsync.when(
                data: (meetings) => meetings.isEmpty
                    ? Card(
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.description_outlined,
                                size: 30,
                                color: WorkspaceColors.primary,
                              ),
                              const SizedBox(height: 12),
                              Text('아직 회의록이 없어요', style: textTheme.titleMedium),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => context.go('/'),
                                icon: const Icon(Icons.upload_file_outlined),
                                label: const Text('파일로 회의록 만들기'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final meeting in meetings)
                            _MeetingCard(meeting: meeting),
                        ],
                      ),
                loading: () => const Padding(
                  padding: EdgeInsets.all(32),
                  child: LoadingView(),
                ),
                error: (error, _) => ErrorRetryView(
                  error: error,
                  onRetry: () => ref.invalidate(meetingsProvider),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MeetingCard extends ConsumerWidget {
  const _MeetingCard({required this.meeting});

  final Meeting meeting;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textTheme = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(
          meeting.status == MeetingStatus.completed
              ? '/detail/${meeting.id}'
              : '/result/${meeting.id}',
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final title = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: WorkspaceColors.primarySoft,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.description_outlined,
                      size: 19,
                      color: WorkspaceColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(meeting.title, style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          meeting.formattedDate,
                          style: textTheme.bodySmall?.copyWith(
                            color: WorkspaceColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
              final controls = Wrap(
                spacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MeetingStatusBadge(meeting),
                  const SizedBox(width: 6),
                  IconButton(
                    onPressed: () =>
                        renameMeeting(context, ref, meeting.id, meeting.title),
                    icon: const Icon(Icons.edit_outlined, size: 19),
                    color: WorkspaceColors.primary,
                    tooltip: '이름 변경',
                  ),
                  IconButton(
                    onPressed: () => confirmDeleteMeeting(
                      context,
                      ref,
                      meeting.id,
                      meeting.title,
                    ),
                    icon: const Icon(Icons.delete_outline, size: 20),
                    color: Theme.of(context).colorScheme.error,
                    tooltip: '삭제',
                  ),
                ],
              );

              if (constraints.maxWidth < 600) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [title, const SizedBox(height: 6), controls],
                );
              }
              return Row(
                children: [
                  Expanded(child: title),
                  const SizedBox(width: 14),
                  controls,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
