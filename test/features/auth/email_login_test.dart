import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';
import 'package:meet_docs_web/core/utils/auth_broadcast.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/auth/data/auth_repository.dart';
import 'package:meet_docs_web/features/auth/provider/auth_provider.dart';
import 'package:meet_docs_web/features/auth/view/login_screen.dart';
import 'package:meet_docs_web/features/auth/view/reset_password_screen.dart';
import 'package:meet_docs_web/features/auth/view/signup_screen.dart';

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
  @override
  Future<String> verifyResetCode(String code) async => 'a@b.com';
  @override
  Future<void> confirmReset(String code, String newPassword) =>
      _do('confirm:$code');
  @override
  Future<void> applyEmailCode(String code) => _do('apply:$code');
}

class _FakeBroadcast implements AuthBroadcast {
  final c = StreamController<String>.broadcast();
  final sent = <String>[];
  @override
  Stream<String> get passwordResets => c.stream;
  @override
  void announcePasswordReset(String email) => sent.add(email);
  @override
  void dispose() {}
}

void main() {
  late _FakeRepo repo;
  late _FakeBroadcast broadcast;

  Future<void> pump(WidgetTester tester, {String start = loginPath}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _FakeRepo();
    broadcast = _FakeBroadcast();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(repo),
          authBroadcastProvider.overrideWithValue(broadcast),
          authStatusProvider.overrideWith(
            (ref) => Stream.value(AuthStatus.signedOut),
          ),
        ],
        child: MaterialApp.router(
          theme: workspaceTheme(),
          routerConfig: GoRouter(
            initialLocation: start,
            routes: [
              GoRoute(
                path: loginPath,
                builder: (_, s) => LoginScreen(
                  initialEmail: s.uri.queryParameters['email'],
                  passwordChanged: s.uri.queryParameters['reset'] == 'done',
                ),
              ),
              GoRoute(
                path: signupPath,
                builder: (_, _) => const SignupScreen(),
              ),
              GoRoute(
                path: resetPasswordPath,
                builder: (_, state) => ResetPasswordScreen(
                  initialEmail: state.uri.queryParameters['email'],
                ),
              ),
            ],
          ),
        ),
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
    expect(gap, greaterThanOrEqualTo(22));
    final buttonGap =
        tester.getTopLeft(find.widgetWithText(FilledButton, '로그인')).dy -
        tester.getBottomLeft(field('비밀번호')).dy;
    expect(buttonGap, greaterThanOrEqualTo(32));
  });

  testWidgets('이메일로 로그인한다', (tester) async {
    await pump(tester);
    await tester.enterText(field('이메일'), ' a@b.com ');
    await tester.enterText(field('비밀번호'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(repo.calls, ['signIn:a@b.com:secret1']);
  });

  testWidgets('회원가입을 누르면 회원가입 페이지로 간다', (tester) async {
    await pump(tester);
    await tester.ensureVisible(find.text('회원가입'));
    await tester.pump();
    await tester.tap(find.text('회원가입'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(SignupScreen), findsOneWidget);
    expect(field('비밀번호 확인'), findsOneWidget);
  });

  testWidgets('회원가입 페이지: 비밀번호 확인이 다르면 가입하지 않는다', (tester) async {
    await pump(tester, start: signupPath);
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.enterText(field('비밀번호'), 'secret1');
    await tester.enterText(field('비밀번호 확인'), 'secret2');
    await tester.tap(find.widgetWithText(FilledButton, '회원가입'));
    await tester.pump();
    expect(repo.calls, isEmpty);
    expect(find.text('비밀번호가 서로 달라요'), findsOneWidget);
  });

  testWidgets('회원가입 페이지: 가입하고 인증 메일 안내를 띄운다', (tester) async {
    await pump(tester, start: signupPath);
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.enterText(field('비밀번호'), 'secret1');
    await tester.enterText(field('비밀번호 확인'), 'secret1');
    await tester.tap(find.widgetWithText(FilledButton, '회원가입'));
    await tester.pump();
    expect(repo.calls, ['signUp:a@b.com:secret1']);
    expect(find.textContaining('인증 메일'), findsOneWidget);
  });

  testWidgets('회원가입 페이지에서 로그인으로 돌아갈 수 있다', (tester) async {
    await pump(tester, start: signupPath);
    await tester.ensureVisible(find.text('로그인'));
    await tester.pump();
    await tester.tap(find.text('로그인'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(SignupScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('비어 있으면 보내지 않고 알려 준다', (tester) async {
    await pump(tester);
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pump();
    expect(repo.calls, isEmpty);
    expect(find.text('이메일과 비밀번호를 입력해 주세요'), findsOneWidget);
  });

  testWidgets('"비밀번호를 잊었어요"는 재설정 페이지로 가고, 입력한 이메일을 이어받는다', (tester) async {
    await pump(tester);
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.ensureVisible(find.text('비밀번호를 잊었어요'));
    await tester.tap(find.text('비밀번호를 잊었어요'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(ResetPasswordScreen), findsOneWidget);
    expect(repo.calls, isEmpty);
    expect(tester.widget<TextField>(field('이메일')).controller!.text, 'a@b.com');
  });

  testWidgets('재설정 페이지에서 메일을 보내면 보낸 주소를 알려 준다', (tester) async {
    await pump(tester, start: resetPasswordPath);
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 보내기'));
    await tester.pump();
    expect(find.text('이메일을 입력해 주세요'), findsOneWidget);
    expect(repo.calls, isEmpty);

    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 보내기'));
    await tester.pump();
    expect(repo.calls, ['reset:a@b.com']);
    expect(find.textContaining('a@b.com 로 재설정 메일을 보냈어요'), findsOneWidget);
  });

  testWidgets('다른 탭에서 비밀번호를 바꾸면 재설정 페이지가 알리고 로그인으로 넘어간다', (tester) async {
    await pump(tester, start: resetPasswordPath);
    await tester.enterText(field('이메일'), 'a@b.com');
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 보내기'));
    await tester.pump();

    broadcast.c.add('a@b.com');
    await tester.pump();
    expect(find.text('비밀번호가 변경되었습니다!'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('비밀번호가 변경되었습니다! 새 비밀번호로 로그인해 주세요.'), findsOneWidget);
    expect(tester.widget<TextField>(field('이메일')).controller!.text, 'a@b.com');
  });

  testWidgets('비밀번호를 바꾸고 로그인으로 돌아오면 처음 열어 둔 재설정 창에도 알린다', (
    tester,
  ) async {
    await pump(tester, start: '$loginPath?reset=done&email=a%40b.com');
    expect(broadcast.sent, ['a@b.com']);
    expect(find.text('비밀번호가 변경되었습니다! 새 비밀번호로 로그인해 주세요.'), findsOneWidget);
  });

  testWidgets('평소 로그인 화면은 알리지 않는다', (tester) async {
    await pump(tester);
    expect(broadcast.sent, isEmpty);
  });

  testWidgets('재설정 페이지에서 로그인으로 돌아간다', (tester) async {
    await pump(tester, start: resetPasswordPath);
    await tester.tap(find.text('로그인으로 돌아가기'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.byType(ResetPasswordScreen), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('재설정 메일 오류는 한국어로 알려 준다', (tester) async {
    await pump(tester, start: resetPasswordPath);
    repo.error = FirebaseAuthException(code: 'invalid-email');
    await tester.enterText(field('이메일'), 'abc');
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 보내기'));
    await tester.pump();
    expect(find.text('이메일 형식이 맞지 않아요'), findsOneWidget);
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
    String m(String code) =>
        authErrorMessage(FirebaseAuthException(code: code));
    expect(m('email-already-in-use'), '이미 가입된 이메일이에요. 로그인해 주세요');
    expect(m('weak-password'), '비밀번호는 6자 이상이어야 해요');
    expect(m('invalid-email'), '이메일 형식이 맞지 않아요');
    expect(m('too-many-requests'), contains('잠시 후'));
    expect(m('operation-not-allowed'), contains('이메일 로그인'));
  });
}
