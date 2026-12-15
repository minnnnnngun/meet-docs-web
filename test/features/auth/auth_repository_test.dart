import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';

class _User extends Fake implements User {
  ActionCodeSettings? sent;
  int calls = 0;
  @override
  Future<void> sendEmailVerification([ActionCodeSettings? settings]) async {
    calls++;
    sent = settings;
  }
}

class _Auth extends Fake implements FirebaseAuth {
  final user = _User();
  String? resetEmail;
  ActionCodeSettings? resetSettings;
  @override
  User? get currentUser => user;
  @override
  Future<void> sendPasswordResetEmail({
    required String email,
    ActionCodeSettings? actionCodeSettings,
  }) async {
    resetEmail = email;
    resetSettings = actionCodeSettings;
  }
}

void main() {
  test('재설정 메일: 기본 페이지에서 바꾼 뒤 "계속"을 누르면 MeetDocs 로그인으로 돌아온다', () async {
    final auth = _Auth();
    final repo = AuthRepository(auth, origin: () => 'https://x.web.app');
    await repo.sendPasswordReset('a@b.com');
    expect(auth.resetEmail, 'a@b.com');
    expect(
      auth.resetSettings?.url,
      'https://x.web.app/login?reset=done&email=a%40b.com',
    );
    expect(auth.resetSettings?.handleCodeInApp, isFalse);
  });

  test('인증 메일: 인증한 뒤 "계속"을 누르면 MeetDocs로 돌아온다', () async {
    final auth = _Auth();
    final repo = AuthRepository(auth, origin: () => 'https://x.web.app');
    await repo.resendVerification();
    expect(auth.user.calls, 1);
    expect(auth.user.sent?.url, 'https://x.web.app/');
    expect(auth.user.sent?.handleCodeInApp, isFalse);
  });
}
