import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/firebase/data_scope.dart';
import '../../../core/firebase/firebase_providers.dart';
import '../../processing/processing_provider.dart';
import '../../../core/router/auth_redirect.dart';
import '../data/auth_repository.dart';

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(firebaseAuthProvider)),
);

/// 로그인 상태 + 팀원 여부.
/// config/team 문서는 팀원만 읽을 수 있으므로(firestore.rules) 읽기가
/// 권한 거부되면 게스트(자기 데이터만 보는 체험 공간)로 본다.
final authStatusProvider = StreamProvider<AuthStatus>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  final db = ref.watch(firestoreProvider);
  return auth.authStateChanges().asyncMap((User? user) async {
    if (user == null) return AuthStatus.signedOut;
    // 인증 메일을 확인하고 나면 currentUser가 새 정보를 갖는다(reload 뒤).
    final current = auth.currentUser ?? user;
    if (current.email != null && !current.emailVerified) {
      return AuthStatus.unverified;
    }
    try {
      await db.doc('config/team').get();
      return AuthStatus.teamMember;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return AuthStatus.guest;
      return AuthStatus.error;
    } catch (_) {
      return AuthStatus.error;
    }
  });
});

/// 인증 메일을 마지막으로 보낸 때(가입 또는 다시 보내기). 다시 보내기를 60초 막는 데 쓴다.
final verificationSentAtProvider = StateProvider<DateTime?>((ref) => null);

/// 지금 로그인한 사람의 데이터 공간. 팀원은 팀 공간, 그 외는 자기 공간.
final dataScopeProvider = Provider<DataScope>((ref) {
  final status = ref.watch(authStatusProvider).valueOrNull;
  final uid = ref.watch(authUidProvider).valueOrNull;
  return status == AuthStatus.guest && uid != null
      ? DataScope.guest(uid)
      : const DataScope.team();
});

/// 게스트의 오늘 남은 회의 생성 횟수. 팀원이면 null(제한 없음).
final guestRemainingProvider = StreamProvider<int?>((ref) {
  final repo = ref.watch(meetingRepositoryProvider);
  if (!repo.scope.isGuest) return Stream.value(null);
  return repo.watchTodayUsage().map(
    (used) => (guestDailyLimit - used).clamp(0, guestDailyLimit),
  );
});
