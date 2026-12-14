import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/error_message.dart';
import '../../shared/widgets/app_modal.dart';
import '../../shared/widgets/rename_dialog.dart';
import 'provider/meeting_provider.dart';

// 화면 갱신은 Firestore 실시간 구독이 맡는다(쓰기 즉시 로컬에 반영).

void _snack(BuildContext context, String text) {
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

Future<void> renameMeeting(
  BuildContext context,
  WidgetRef ref,
  String meetingId,
  String currentTitle,
) async {
  final newTitle = await showRenameDialog(
    context,
    title: '회의 이름 변경',
    initialValue: currentTitle,
  );
  if (newTitle == null || newTitle == currentTitle) return;
  try {
    await ref.read(meetingRepositoryProvider).rename(meetingId, newTitle);
  } catch (e) {
    if (context.mounted) _snack(context, '이름 변경 실패: ${friendlyError(e)}');
  }
}

/// 확인 후 삭제. 삭제했으면 true.
Future<bool> confirmDeleteMeeting(
  BuildContext context,
  WidgetRef ref,
  String meetingId,
  String title,
) async {
  final ok = await showConfirmModal(
    context,
    title: '회의 삭제',
    message: '"$title" 회의를 삭제할까요?\n안건과 할 일이 모두 삭제되며 되돌릴 수 없어요.',
    confirmLabel: '삭제',
    danger: true,
  );
  if (!ok) return false;
  try {
    await ref.read(meetingRepositoryProvider).delete(meetingId);
    if (context.mounted) _snack(context, '회의를 삭제했어요');
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, '삭제 실패: ${friendlyError(e)}');
    return false;
  }
}

Future<void> setActionChecked(
  BuildContext context,
  WidgetRef ref,
  String meetingId,
  String itemId,
  int index,
  String text,
  bool checked,
) async {
  try {
    await ref
        .read(meetingRepositoryProvider)
        .setActionChecked(meetingId, itemId, index, checked, text);
  } catch (e) {
    if (context.mounted) _snack(context, '저장 실패: ${friendlyError(e)}');
  }
}

/// 할 일 삭제. 성공하면 true.
Future<bool> deleteActionItem(
  BuildContext context,
  WidgetRef ref,
  String meetingId,
  String itemId,
  int index,
  String text,
) async {
  try {
    await ref
        .read(meetingRepositoryProvider)
        .deleteActionItem(meetingId, itemId, index, text);
    return true;
  } catch (e) {
    if (context.mounted) _snack(context, '삭제 실패: ${friendlyError(e)}');
    return false;
  }
}
