import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/error_message.dart';
import '../../shared/widgets/rename_dialog.dart';
import 'provider/meeting_provider.dart';

// 회의 이름 변경: 다이얼로그 → 목록/상세에 즉시 반영(낙관적 업데이트) → 서버 저장.
// 실패하면 서버 상태로 되돌리고 에러를 안내한다.
Future<void> renameMeeting(
  BuildContext context,
  WidgetRef ref,
  int meetingId,
  String currentTitle,
) async {
  final newTitle = await showRenameDialog(
    context,
    title: '회의 이름 변경',
    initialValue: currentTitle,
  );
  if (newTitle == null || newTitle == currentTitle) return;

  ref.read(meetingsProvider.notifier).optimisticRenameTitle(meetingId, newTitle);
  // 상세 provider는 이미 열려있을 때만 갱신 — 없으면 굳이 새로 fetch하지 않는다
  if (ref.exists(meetingDetailProvider(meetingId))) {
    ref
        .read(meetingDetailProvider(meetingId).notifier)
        .optimisticRenameTitle(newTitle);
  }

  try {
    await ref.read(updateMeetingTitleProvider)(meetingId, newTitle);
  } catch (e) {
    ref.invalidate(meetingsProvider);
    ref.invalidate(meetingDetailProvider(meetingId));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('이름 변경 실패: ${friendlyError(e)}')));
    }
  }
}
