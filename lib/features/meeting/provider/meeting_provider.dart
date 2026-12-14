import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/firebase_providers.dart';
import '../../auth/provider/auth_provider.dart' show dataScopeProvider;
import '../../processing/processing_provider.dart';
import '../../todo/data/todo_repository.dart';
import '../../todo/model/todo_entry.dart';
import '../model/meeting_model.dart';

export '../../processing/processing_provider.dart'
    show meetingRepositoryProvider;

/// 회의록 목록(최근 순). Firestore 실시간 구독이라 다른 팀원 변경도 바로 반영된다.
final meetingsProvider = StreamProvider<List<Meeting>>(
  (ref) => ref.watch(meetingRepositoryProvider).watchAll(),
);

/// 회의 하나(안건 포함).
/// 안건까지 붙은 회의 목록(홈·회의록 기록 화면).
final meetingsWithAgendaProvider = StreamProvider<List<Meeting>>(
  (ref) => ref.watch(meetingRepositoryProvider).watchAllWithAgenda(),
);

final meetingDetailProvider = StreamProvider.family<Meeting, String>(
  (ref, id) => ref.watch(meetingRepositoryProvider).watch(id),
);

final todoRepositoryProvider = Provider<TodoRepository>((ref) {
  // 로그인 사용자가 바뀌면 새로 만들어 이전 구독·권한 오류를 버린다.
  ref.watch(authUidProvider.select((v) => v.valueOrNull));
  return TodoRepository(
    ref.watch(firestoreProvider),
    scope: ref.watch(dataScopeProvider),
  );
});

/// 모든 회의의 할 일.
final todosProvider = StreamProvider<List<TodoEntry>>(
  (ref) => ref.watch(todoRepositoryProvider).watchAll(),
);
