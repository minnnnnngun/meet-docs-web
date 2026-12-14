import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_providers.dart';
import '../auth/provider/auth_provider.dart' show dataScopeProvider;
import '../../core/utils/leave_guard.dart';
import '../meeting/data/meeting_repository.dart';
import 'ai/firebase_ai_client.dart';
import 'audio/platform_audio_preparer.dart';
import 'meeting_processor.dart';

final meetingRepositoryProvider = Provider<MeetingRepository>((ref) {
  // 로그인 사용자가 바뀌면 새로 만들어 이전 구독·권한 오류를 버린다.
  ref.watch(authUidProvider.select((v) => v.valueOrNull));
  return MeetingRepository(
    ref.watch(firestoreProvider),
    ref.watch(currentUserEmailProvider),
    scope: ref.watch(dataScopeProvider),
  );
});

final meetingProcessorProvider = Provider<MeetingProcessor>(
  (ref) => MeetingProcessor(
    ref.watch(meetingRepositoryProvider),
    WebAudioPreparer(),
    FirebaseAiClient(),
  ),
);

/// 이 탭에서 지금 처리 중인 회의 ID들. 화면과 따로 살아 있어서
/// 다른 메뉴로 이동해도 처리가 계속된다.
class ProcessingNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => const {};

  Future<void> start(
    String meetingId,
    Uint8List bytes,
    String fileName,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _run(
    meetingId,
    () => ref
        .read(meetingProcessorProvider)
        .processAudio(
          meetingId,
          bytes,
          fileName,
          sectionTitles,
          participants: participants,
        ),
  );

  Future<void> reanalyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _run(
    meetingId,
    () => ref
        .read(meetingProcessorProvider)
        .reanalyze(
          meetingId,
          rawText,
          sectionTitles,
          participants: participants,
        ),
  );

  Future<void> _run(String id, Future<void> Function() job) async {
    if (state.contains(id)) return;
    state = {...state, id};
    setLeaveGuard(true);
    try {
      await job();
    } finally {
      state = {...state}..remove(id);
      setLeaveGuard(state.isNotEmpty);
    }
  }
}

final processingProvider = NotifierProvider<ProcessingNotifier, Set<String>>(
  ProcessingNotifier.new,
);
