import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/workspace_theme.dart';
import '../../../shared/widgets/async_views.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/sidebar.dart';
import '../provider/meeting_provider.dart';

class TranscriptScreen extends ConsumerWidget {
  final String meetingId;
  const TranscriptScreen({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final meetingAsync = ref.watch(meetingDetailProvider(meetingId));
    final textTheme = Theme.of(context).textTheme;

    return WorkspaceScaffold(
      title: '원문',
      body: meetingAsync.when(
        data: (meeting) {
          final rawText = meeting.rawText ?? '';
          return SingleChildScrollView(
            child: WorkspacePage(
              maxWidth: 940,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton.icon(
                        onPressed: () => context.canPop()
                            ? context.pop()
                            : context.go('/detail/$meetingId'),
                        icon: const Icon(Icons.arrow_back, size: 18),
                        label: const Text('회의록으로'),
                      ),
                      if (rawText.isNotEmpty)
                        OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: rawText));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('복사되었습니다')),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 18),
                          label: const Text('복사'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text(meeting.title, style: textTheme.headlineMedium),
                  const SizedBox(height: 8),
                  Text(
                    '음성에서 받아쓴 원문',
                    style: TextStyle(color: WorkspaceColors.muted),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: rawText.isEmpty
                          ? Padding(
                              padding: EdgeInsets.symmetric(vertical: 28),
                              child: Column(
                                children: [
                                  Icon(
                                    Icons.mic_off_outlined,
                                    size: 32,
                                    color: WorkspaceColors.muted,
                                  ),
                                  SizedBox(height: 12),
                                  Text(
                                    '원본 텍스트가 없습니다',
                                    style: TextStyle(
                                      color: WorkspaceColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : SelectableText(
                              rawText,
                              style: const TextStyle(height: 1.75),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const DetailSkeleton(),
        error: (error, _) => ErrorRetryView(
          error: error,
          onRetry: () => ref.invalidate(meetingDetailProvider(meetingId)),
        ),
      ),
    );
  }
}
