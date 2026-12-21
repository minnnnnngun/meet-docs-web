// v11 (2026-12-21): aiClientProvider·jsonWriterProvider(HWP 칸 글쓰기)로 AI를 나눠 쓴다.
// v8 (2026-12-17): regroup(양식 바꿀 때 정리된 안건으로 다시 나누기).
// v3 (2026-12-16): Claude가 쓰는 중인 정리 글을 회의별로 담는 analysisPreviewProvider를 더했다.
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/firebase/firebase_providers.dart';
import '../../core/router/auth_redirect.dart';
import '../auth/provider/auth_provider.dart'
    show authStatusProvider, dataScopeProvider;
import '../../core/utils/leave_guard.dart';
import '../meeting/data/meeting_repository.dart';
import '../glossary/glossary_repository.dart';
import '../meeting/model/meeting_model.dart';
import 'audio/audio_cache.dart';
import 'ai/claude_analysis.dart';
import 'ai/fallback_transcription.dart';
import 'ai/firebase_ai_client.dart';
import 'audio/platform_audio_preparer.dart';
import 'ai/json_writer.dart';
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

/// 받아쓰기는 Gemini, 정리는 Claude(팀원)·Gemini. HWP 칸 글쓰기(JsonWriter)도 맡는다.
final aiClientProvider = Provider<ClaudeFirstAnalysis>((ref) {
  final ai = FirebaseAiClient();
  final isTeam =
      ref.watch(authStatusProvider).valueOrNull == AuthStatus.teamMember;
  final auth = ref.watch(firebaseAuthProvider);
  return ClaudeFirstAnalysis(
    inner: FallbackTranscription(
      dedicated: ai.transcribeDedicated,
      general: ai,
    ),
    workerUrl: claudeWorkerUrl,
    enabled: isTeam,
    idToken: () async => auth.currentUser?.getIdToken(),
  );
});

/// HWP 양식 칸에 넣을 글을 쓰는 AI. 테스트에서 가짜로 바꾼다.
final jsonWriterProvider = Provider<JsonWriter>(
  (ref) => ref.watch(aiClientProvider),
);

final meetingProcessorProvider = Provider<MeetingProcessor>((ref) {
  return MeetingProcessor(
    ref.watch(meetingRepositoryProvider),
    WebAudioPreparer(),
    ref.watch(aiClientProvider),
    onAnalysisText: (id, text) =>
        ref.read(analysisPreviewProvider.notifier).set(id, text),
  );
});

/// 회의별로 지금까지 받은 정리 결과 글(Claude가 쓰는 중). 처리 화면에 미리 보여 준다.
class AnalysisPreviewNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => const {};

  void set(String meetingId, String? text) {
    final next = Map.of(state);
    if (text == null || text.isEmpty) {
      if (!next.containsKey(meetingId)) return;
      next.remove(meetingId);
    } else {
      next[meetingId] = text;
    }
    state = next;
  }
}

final analysisPreviewProvider =
    NotifierProvider<AnalysisPreviewNotifier, Map<String, String>>(
      AnalysisPreviewNotifier.new,
    );

/// 이 탭에서 지금 처리 중인 회의 ID들. 화면과 따로 살아 있어서
/// 다른 메뉴로 이동해도 처리가 계속된다.
class ProcessingNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    // 오래 남은 임시 음성(사흘 넘은 것)을 정리한다.
    Future.microtask(() async {
      try {
        await ref.read(audioCacheProvider).prune(const Duration(days: 3));
      } catch (_) {}
    });
    return const {};
  }

  Future<void> start(
    String meetingId,
    Uint8List bytes,
    String fileName,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _run(meetingId, () async {
    // 실패해도 다시 올리지 않게 음성을 이 브라우저에 잠시 보관한다.
    final cache = ref.read(audioCacheProvider);
    try {
      await cache.put(meetingId, bytes, fileName);
    } catch (_) {}
    final ok = await ref
        .read(meetingProcessorProvider)
        .processAudio(
          meetingId,
          bytes,
          fileName,
          sectionTitles,
          participants: participants,
          terms: await _terms(),
        );
    if (ok) {
      try {
        await cache.remove(meetingId);
      } catch (_) {}
    }
    ref.invalidate(hasCachedAudioProvider(meetingId));
  });

  /// 이 브라우저에 보관된 음성으로 다시 처리한다. 음성이 없으면 false.
  Future<bool> retryWithCachedAudio(Meeting meeting) async {
    final cached = await ref.read(audioCacheProvider).get(meeting.id);
    if (cached == null) return false;
    await start(
      meeting.id,
      cached.bytes,
      cached.fileName,
      meeting.sectionTitles,
      participants: meeting.participantList,
    );
    return true;
  }

  Future<void> reanalyze(
    String meetingId,
    String rawText,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _run(
    meetingId,
    () async => ref
        .read(meetingProcessorProvider)
        .reanalyze(
          meetingId,
          rawText,
          sectionTitles,
          participants: participants,
          terms: await _terms(),
        ),
  );

  /// 양식을 바꿀 때: 정리된 안건을 새 양식에 맞춰 다시 나눈다.
  Future<void> regroup(
    String meetingId,
    List<AgendaItem> items,
    List<String> sectionTitles, {
    List<String> participants = const [],
  }) => _run(
    meetingId,
    () async => ref
        .read(meetingProcessorProvider)
        .regroup(
          meetingId,
          items,
          sectionTitles,
          participants: participants,
          terms: await _terms(),
        ),
  );

  /// 자주 쓰는 용어. 읽지 못해도 처리는 막지 않는다.
  Future<List<String>> _terms() async {
    try {
      return await ref.read(glossaryRepositoryProvider).load();
    } catch (_) {
      return const [];
    }
  }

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

/// 이 브라우저에 다시 처리할 음성이 남아 있는지.
final hasCachedAudioProvider = FutureProvider.autoDispose.family<bool, String>(
  (ref, meetingId) => ref.watch(audioCacheProvider).has(meetingId),
);
