import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/auth/view/login_screen.dart';

class _FakeRepo implements AuthRepository {
  final calls = <String>[];
  Object? error;

  Future<void> _do(String call) async {
    calls.add(call);
    if (error != null) throw error!;
  }

  @override
  Future<void> signInWithGoogle() => _do('google');
  @override
  Future<void> signInWithEmail(String email, String password) =>
      _do('signIn:$email:$password');
  @override
  Future<void> signUpWithEmail(String email, String password) =>
      _do('signUp:$email:$password');
  @override
  Future<void> sendPasswordReset(String email) => _do('reset:$email');
  @override
  Future<void> resendVerification() => _do('resend');
  @override
  Future<bool> refreshVerification() async {
    calls.add('refresh');
    return true;
  }

  @override
  Future<void> signOut() => _do('signOut');
}

void main() {
  late _FakeRepo repo;

  Future<void> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _FakeRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          authStatusProvider.overrideWith(
            (ref) => Stream.value(AuthStatus.signedOut),
          ),
        ],
        child: MaterialApp(theme: workspaceTheme(), home: const LoginScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('이메일·비밀번호 입력칸이 Google 버튼 위에 있다', (tester) async {
    await pump(tester);
    final email = tester.getCenter(field('이메일'));
    final google = tester.getCenter(find.text('Google로 계속하기'));
    expect(field('비밀번호'), findsOneWidget);
    expect(email.dy, lessThan(google.dy));
  });

  testWidgets('회원가입·비밀번호 찾기 링크는 Google 버튼 아래, 입력칸 사이는 넉넉히', (tester) async {
    await pump(tester);
    final google = tester.getCenter(find.text('Google로 계속하기'));
    expect(tester.getCenter(find.text('회원가입')).dy, greaterThan(google.dy));
    expect(
      tester.getCenter(find.text('비밀번호를 잊었어요')).dy,
      greaterThan(google.dy),
    );
    final gap =
        tester.getTopLeft(field('비밀번호')).dy -
        tester.getBottomLeft(field('이메일')).dy;
    expect(gap, greaterThanOrEqualTo(18));
  });

  testWidgets('이메일로 로그인한다', (tester) async {
    await pump(tester);
    await tester.enterText(field('이메일'), ' a@b.com ');
    await tester.enterText(field('비밀번호'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(repo.calls, ['signIn:a@b.com:secret1']);
  });

  testWidgets('회원가입으로 바꾸면 가입하고 인증 메일 안내를 띄운다', (tester) async {
    await pump(tester);
    await tester.tap(find.text('회원가입'));
    await tester.pump();
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.enterText(field('비밀번호'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, '회원가입'));
    await tester.pump();
    expect(repo.calls, ['signUp:a@b.com:secret1']);
    expect(find.textContaining('인증 메일'), findsOneWidget);
  });

  testWidgets('비어 있으면 보내지 않고 알려 준다', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(repo.calls, isEmpty);
    expect(find.text('이메일과 비밀번호를 입력해 주세요'), findsOneWidget);
  });

  testWidgets('비밀번호를 잊으면 입력한 이메일로 재설정 메일을 보낸다', (tester) async {
    await pump(tester);
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.tap(find.text('비밀번호를 잊었어요'));
    await tester.pump();
    expect(repo.calls, ['reset:a@b.com']);
    expect(find.textContaining('재설정 메일'), findsOneWidget);
  });

  testWidgets('틀리면 한국어로 알려 준다', (tester) async {
    await pump(tester);
    repo.error = FirebaseAuthException(code: 'invalid-credential');
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.enterText(field('비밀번호'), 'wrong12');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(find.text('이메일 또는 비밀번호가 맞지 않아요'), findsOneWidget);
  });

  test('오류 문구', () {
    String m(String code) => authErrorMessage(FirebaseAuthException(code: code));
    expect(m('email-already-in-use'), '이미 가입된 이메일이에요. 로그인해 주세요');
    expect(m('weak-password'), '비밀번호는 6자 이상이어야 해요');
    expect(m('invalid-email'), '이메일 형식이 맞지 않아요');
    expect(m('too-many-requests'), contains('잠시 후'));
    expect(m('operation-not-allowed'), contains('이메일 로그인'));
  });
}
