import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/workspace_theme.dart';
import '../../core/utils/clock_provider.dart';
import '../../features/processing/processing_provider.dart';

import '../../features/meeting/model/meeting_model.dart';

/// 회의록 처리 상태 배지. 상태는 글자로도 표시한다(색만으로 구분하지 않음).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.status,
    this.stalled = false,
    this.fontSize = 11,
  });

  final MeetingStatus status;
  final bool stalled;
  final double fontSize;

  static ({Color fg, Color bg}) get _processing => WorkspaceColors.dark
      ? (fg: const Color(0xFF9CC4F5), bg: const Color(0xFF1E2C42))
      : (fg: const Color(0xFF2E5F9E), bg: const Color(0xFFE4EFFC));

  @override
  Widget build(BuildContext context) {
    final (text, colors) = stalled
        ? ('중단됨', (fg: WorkspaceColors.muted, bg: WorkspaceColors.soft))
        : switch (status) {
            MeetingStatus.transcribing => ('변환 중', _processing),
            MeetingStatus.analyzing => ('정리 중', _processing),
            MeetingStatus.completed => (
              '완료',
              (
                fg: WorkspaceColors.primaryDeep,
                bg: WorkspaceColors.primarySoft,
              ),
            ),
            MeetingStatus.failed => (
              '실패',
              (fg: WorkspaceColors.danger, bg: WorkspaceColors.dangerSoft),
            ),
          };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: colors.bg,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: fontSize,
          color: colors.fg,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

/// 회의 하나의 배지. 시간이 흐르면 중단 여부를 다시 판단하고,
/// 이 탭에서 처리 중인 회의는 중단으로 보지 않는다.
class MeetingStatusBadge extends ConsumerWidget {
  const MeetingStatusBadge(this.meeting, {super.key, this.fontSize = 11});

  final Meeting meeting;
  final double fontSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final runningHere = ref.watch(processingProvider).contains(meeting.id);
    return StatusBadge(
      status: meeting.status,
      stalled: !runningHere && meeting.isStalled(nowFrom(ref)),
      fontSize: fontSize,
    );
  }
}
