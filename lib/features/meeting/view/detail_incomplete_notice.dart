part of 'detail_screen.dart';

class _IncompleteNotice extends StatelessWidget {
  final Meeting meeting;
  final bool stalled;
  const _IncompleteNotice({required this.meeting, required this.stalled});

  @override
  Widget build(BuildContext context) {
    final (icon, iconColor, title, desc, actionLabel) = stalled
        ? (
            Icons.pause_circle_outline,
            WorkspaceColors.muted,
            '처리가 중단되었어요',
            '처리가 중단되었습니다. 음성 파일을 다시 올려 주세요.',
            '다른 파일 선택',
          )
        : meeting.status == MeetingStatus.failed
        ? (
            Icons.error_outline,
            const Color(0xFFA32D2D),
            '변환에 실패했어요',
            meeting.error ?? '음성을 회의록으로 정리하는 중 문제가 생겼어요.',
            '자세히 보기',
          )
        : (
            Icons.autorenew,
            WorkspaceColors.primary,
            '회의록을 만들고 있어요',
            '음성을 텍스트로 바꾸고 AI가 안건별로 정리하는 중이에요.',
            '진행 상황 보기',
          );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: WorkspaceColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(icon, size: 40, color: iconColor),
          const SizedBox(height: 16),
          Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            desc,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: WorkspaceColors.muted),
          ),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => stalled
                ? context.go('/')
                : context.push('/result/${meeting.id}'),
            style: OutlinedButton.styleFrom(
              foregroundColor: WorkspaceColors.primary,
              side: const BorderSide(color: WorkspaceColors.line),
            ),
            child: Text(actionLabel),
          ),
        ],
      ),
    );
  }
}

// 할 일 체크리스트. 체크·삭제는 Firestore에 바로 쓰고, 화면은 실시간 구독이 갱신한다.
