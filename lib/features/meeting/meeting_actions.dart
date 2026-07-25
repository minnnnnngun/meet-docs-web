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

// 할 일 삭제(필요없거나 다 한 항목 정리): 즉시 반영(낙관적 업데이트) → 서버 저장.
// 실패하면 되돌리고 에러를 안내한다. 목록 화면(할 일 모아보기)도 다음 방문 시
// 최신 상태로 보이도록 무효화한다. 성공 여부를 반환 — 호출한 화면이 자체적으로
// 낙관적 표시(예: 목록에서 즉시 숨기기)를 하고 있다면 실패 시 되돌리는 데 쓴다.
Future<bool> deleteActionItem(
  BuildContext context,
  WidgetRef ref,
  int meetingId,
  int itemId,
  int index,
) async {
  // 상세 provider는 이미 열려있을 때만 갱신 — 없으면 굳이 새로 fetch하지 않는다
  if (ref.exists(meetingDetailProvider(meetingId))) {
    ref
        .read(meetingDetailProvider(meetingId).notifier)
        .optimisticRemoveActionItem(itemId, index);
  }

  try {
    await ref.read(deleteActionItemProvider)(itemId, index);
    ref.invalidate(todosProvider);
    return true;
  } catch (e) {
    ref.invalidate(meetingDetailProvider(meetingId));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('삭제 실패: ${friendlyError(e)}')));
    }
    return false;
  }
}
