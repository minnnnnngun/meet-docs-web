import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../model/meeting_model.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/constants/api_constants.dart';

final dioProvider = Provider((ref) => DioClient().dio);

// AsyncNotifier로 두는 이유: 이름 변경처럼 서버 응답을 기다리지 않고
// 목록에 바로 반영하는 낙관적 업데이트를 하려면 state를 직접 쓸 수 있어야 한다
// (일반 FutureProvider는 invalidate로만 갱신 가능해 전체 재조회가 필요함).
class MeetingsNotifier extends AsyncNotifier<List<Meeting>> {
  @override
  Future<List<Meeting>> build() async {
    final dio = ref.read(dioProvider);
    final response = await dio.get(ApiConstants.meetings);
    return (response.data as List).map((e) => Meeting.fromJson(e)).toList();
  }

  // 서버 응답을 기다리지 않고 목록의 제목만 즉시 교체(낙관적 업데이트)
  void optimisticRenameTitle(int meetingId, String newTitle) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final m in current)
        if (m.meetingId == meetingId) m.copyWith(title: newTitle) else m,
    ]);
  }

  // 삭제한 회의를 목록에서 즉시 제거(낙관적 업데이트)
  void optimisticRemove(int meetingId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final m in current)
        if (m.meetingId != meetingId) m,
    ]);
  }
}

final meetingsProvider = AsyncNotifierProvider<MeetingsNotifier, List<Meeting>>(
  MeetingsNotifier.new,
);

class MeetingDetailNotifier extends FamilyAsyncNotifier<Meeting, int> {
  @override
  Future<Meeting> build(int meetingId) async {
    final dio = ref.read(dioProvider);
    final response = await dio.get(ApiConstants.meeting(meetingId));
    return Meeting.fromJson(response.data);
  }

  void optimisticRenameTitle(String newTitle) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData(current.copyWith(title: newTitle));
  }

  // 할 일 삭제를 목록 재조회 없이 즉시 반영.
  // actionChecked는 actionItems보다 짧을 수 있으므로(서버가 null/빈 배열을 줄 수 있음)
  // 지우기 전에 actionItems 길이에 맞춰 false로 채운 뒤 같은 인덱스를 제거한다.
  void optimisticRemoveActionItem(int itemId, int index) {
    final current = state.valueOrNull;
    if (current == null) return;
    final updatedAgenda = [
      for (final a in current.agendaItems)
        if (a.itemId == itemId)
          a.copyWith(
            actionItems: [...a.actionItems]..removeAt(index),
            actionChecked: [
              for (var i = 0; i < a.actionItems.length; i++) a.isActionChecked(i),
            ]..removeAt(index),
          )
        else
          a,
    ];
    state = AsyncData(current.copyWith(agendaItems: updatedAgenda));
  }
}

final meetingDetailProvider =
    AsyncNotifierProvider.family<MeetingDetailNotifier, Meeting, int>(
      MeetingDetailNotifier.new,
    );

final createMeetingProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (String title, List<String> agenda, List<String> participants) async {
    final response = await dio.post(
      ApiConstants.meetings,
      data: {'title': title, 'agenda': agenda, 'participants': participants},
    );
    return Meeting.fromJson(response.data);
  };
});

class AudioFilesNotifier extends AsyncNotifier<List<AudioFile>> {
  @override
  Future<List<AudioFile>> build() async {
    final dio = ref.read(dioProvider);
    final response = await dio.get(ApiConstants.audioFiles);
    return (response.data as List).map((e) => AudioFile.fromJson(e)).toList();
  }

  void optimisticRenameAudio(int transcriptId, String newName) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final a in current)
        if (a.transcriptId == transcriptId)
          a.copyWith(customName: newName)
        else
          a,
    ]);
  }

  // 삭제한 음성을 목록에서 즉시 제거(낙관적 업데이트)
  void optimisticRemove(int transcriptId) {
    final current = state.valueOrNull;
    if (current == null) return;
    state = AsyncData([
      for (final a in current)
        if (a.transcriptId != transcriptId) a,
    ]);
  }
}

final audioFilesProvider =
    AsyncNotifierProvider<AudioFilesNotifier, List<AudioFile>>(
      AudioFilesNotifier.new,
    );

final savePlatformProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int meetingId, String platform) async {
    final response = await dio.post(
      ApiConstants.savePlatform(meetingId, platform),
    );
    return response.data;
  };
});

final previewProvider = FutureProvider.family<Map<String, dynamic>, int>((
  ref,
  meetingId,
) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get('/api/meetings/$meetingId/preview');
  return response.data as Map<String, dynamic>;
});

final updateRawTextProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int meetingId, String rawText) async {
    final response = await dio.put(
      ApiConstants.updateRawText(meetingId),
      data: {'raw_text': rawText},
    );
    return response.data;
  };
});

// 회의 제목 수정
final updateMeetingTitleProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int meetingId, String title) async {
    await dio.put(
      ApiConstants.updateMeetingTitle(meetingId),
      data: {'title': title},
    );
  };
});

// 음성 이름 수정
final updateAudioNameProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int transcriptId, String name) async {
    await dio.put(
      ApiConstants.updateAudioName(transcriptId),
      data: {'name': name},
    );
  };
});

// 할 일 모아보기 — 전체 회의의 할 일/한 일 집계
final todosProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final dio = ref.read(dioProvider);
  final response = await dio.get(ApiConstants.todos);
  return response.data as Map<String, dynamic>;
});

// 회의 삭제
final deleteMeetingProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int meetingId) async {
    await dio.delete(ApiConstants.deleteMeeting(meetingId));
  };
});

// 할 일 체크 토글
final toggleActionCheckProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int itemId, int index, bool checked) async {
    await dio.put(
      ApiConstants.toggleActionCheck(itemId),
      data: {'index': index, 'checked': checked},
    );
  };
});

// 할 일 삭제
final deleteActionItemProvider = Provider((ref) {
  final dio = ref.read(dioProvider);
  return (int itemId, int index) async {
    await dio.delete(ApiConstants.deleteActionItem(itemId, index));
  };
});
