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
  test('메일 링크는 MeetDocs의 /auth-action 페이지가 직접 처리하도록 보낸다', () {
    final s = emailActionSettings('https://meetdocs-team-1212.web.app');
    expect(s.url, 'https://meetdocs-team-1212.web.app/auth-action');
    expect(s.handleCodeInApp, isTrue);
  });

  test('비밀번호 재설정 메일과 인증 메일에 그 설정을 붙인다', () async {
    final auth = _Auth();
    final repo = AuthRepository(auth, origin: () => 'https://x.web.app');
    await repo.sendPasswordReset('a@b.com');
    expect(auth.resetEmail, 'a@b.com');
    expect(auth.resetSettings?.url, 'https://x.web.app/auth-action');
    expect(auth.resetSettings?.handleCodeInApp, isTrue);

    await repo.resendVerification();
    expect(auth.user.calls, 1);
    expect(auth.user.sent?.url, 'https://x.web.app/auth-action');
  });
}
