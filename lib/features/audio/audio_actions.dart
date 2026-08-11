import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/constants/api_constants.dart';
import '../../shared/widgets/rename_dialog.dart';
import '../../shared/widgets/app_modal.dart';
import '../meeting/provider/meeting_provider.dart';
import '../meeting/model/meeting_model.dart';
import '../../core/network/error_message.dart';

// 새 탭으로 URL 열기 (재생·다운로드 공용). 실패/예외를 스낵바로 안내.
Future<void> _openUrl(BuildContext context, String url, String failMsg) async {
  try {
    final ok = await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failMsg)));
    }
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$failMsg (${friendlyError(e)})')));
    }
  }
}

// 음성 재생: 새 탭에서 파일 URL을 열어 브라우저 기본 플레이어로 재생
Future<void> playAudio(BuildContext context, int transcriptId) =>
    _openUrl(context, ApiConstants.downloadAudioFile(transcriptId), '재생할 수 없습니다');

// 음성 다운로드: attachment URL을 열어 파일로 저장
Future<void> downloadAudio(BuildContext context, int transcriptId) => _openUrl(
  context,
  ApiConstants.downloadAudioFileAttachment(transcriptId),
  '다운로드할 수 없습니다',
);

// 저장된 오디오로 회의록 다시 생성: result 화면으로 이동(STT→분석→저장 재실행).
// 회의가 삭제된 고아 음성(meetingId == null)이면 변환 시작 전 제목을 물어보고
// 새 회의를 만들어 연결한 뒤 이동한다.
Future<void> regenerateMinutes(
  BuildContext context,
  WidgetRef ref,
  AudioFile audio,
) async {
  var meetingId = audio.meetingId;
  try {
    if (meetingId == null) {
      final newTitle = await showRenameDialog(
        context,
        title: '회의록 제목 정하기',
        initialValue: audio.displayName,
      );
      if (newTitle == null || !context.mounted) return; // 취소

      final res = await ref
          .read(dioProvider)
          .post(ApiConstants.newMeetingFromAudio(audio.transcriptId));
      meetingId = res.data['meeting_id'] as int;
      await ref.read(updateMeetingTitleProvider)(meetingId, newTitle);
      ref.invalidate(audioFilesProvider);
      ref.invalidate(meetingsProvider);
    }
    if (context.mounted) context.go('/result/$meetingId');
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('회의록 생성 준비 실패: ${friendlyError(e)}')));
    }
  }
}

// 음성 이름 변경: 다이얼로그 → 목록에 즉시 반영(낙관적 업데이트) → 서버 저장.
// 실패하면 서버 상태로 되돌리고 에러를 안내한다.
Future<void> renameAudio(
  BuildContext context,
  WidgetRef ref,
  AudioFile audio,
) async {
  final newName = await showRenameDialog(
    context,
    title: '음성 이름 변경',
    initialValue: audio.displayName,
  );
  if (newName == null || newName == audio.displayName) return;

  ref
      .read(audioFilesProvider.notifier)
      .optimisticRenameAudio(audio.transcriptId, newName);

  try {
    await ref.read(updateAudioNameProvider)(audio.transcriptId, newName);
  } catch (e) {
    ref.invalidate(audioFilesProvider);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('이름 변경 실패: ${friendlyError(e)}')));
    }
  }
}

// 음성 삭제: 확인 → 삭제 → 목록 갱신
Future<void> deleteAudio(
  BuildContext context,
  WidgetRef ref,
  int transcriptId,
) async {
  final ok = await showConfirmModal(
    context,
    title: '음성 파일 삭제',
    message: '이 음성 파일을 삭제할까요? 되돌릴 수 없어요.',
    confirmLabel: '삭제',
    danger: true,
  );
  if (!ok) return;

  // 목록에서 먼저 지운다(낙관적 업데이트). invalidate로 재조회해서 지우면
  // 재조회가 끝날 때까지(백엔드 콜드스타트 땐 수십 초) 지운 행이 그대로 남아 보인다.
  ref.read(audioFilesProvider.notifier).optimisticRemove(transcriptId);

  try {
    await ref.read(dioProvider).delete(ApiConstants.deleteAudio(transcriptId));
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('음성 파일을 삭제했어요')));
    }
  } catch (e) {
    ref.invalidate(audioFilesProvider); // 낙관적 삭제 되돌리기
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('삭제 실패: ${friendlyError(e)}')));
    }
  }
}
