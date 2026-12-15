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
import 'package:meet_docs_web/features/auth/view/auth_action_screen.dart';

class _FakeBroadcast implements AuthBroadcast {
  final sent = <String>[];
  final _c = StreamController<String>.broadcast();
  @override
  Stream<String> get passwordResets => _c.stream;
  @override
  void announcePasswordReset(String email) => sent.add(email);
  @override
  void dispose() {}
}

class _Repo implements AuthRepository {
  final calls = <String>[];
  Object? verifyError;
  Object? confirmError;
  Object? applyError;

  @override
  Future<String> verifyResetCode(String code) async {
    calls.add('verify:$code');
    if (verifyError != null) throw verifyError!;
    return 'a@b.com';
  }

  @override
  Future<void> confirmReset(String code, String newPassword) async {
    calls.add('confirm:$code:$newPassword');
    if (confirmError != null) throw confirmError!;
  }

  @override
  Future<void> applyEmailCode(String code) async {
    calls.add('apply:$code');
    if (applyError != null) throw applyError!;
  }

  @override
  Future<bool> refreshVerification() async {
    calls.add('refresh');
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Repo repo;
  late _FakeBroadcast broadcast;

  Future<void> pump(WidgetTester tester, String query, {_Repo? r}) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = r ?? _Repo();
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
            initialLocation: '$authActionPath?$query',
            routes: [
              GoRoute(
                path: authActionPath,
                builder: (_, s) => AuthActionScreen(
                  mode: s.uri.queryParameters['mode'],
                  code: s.uri.queryParameters['oobCode'],
                ),
              ),
              GoRoute(
                path: loginPath,
                builder: (_, s) => Scaffold(body: Text('LOGIN ${s.uri.query}')),
              ),
              GoRoute(
                path: resetPasswordPath,
                builder: (_, _) => const Scaffold(body: Text('RESET')),
              ),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('비밀번호 재설정: 계정 이메일을 보여 주고 새 비밀번호로 바꾼다', (tester) async {
    await pump(tester, 'mode=resetPassword&oobCode=C1');
    expect(repo.calls, ['verify:C1']);
    expect(find.textContaining('a@b.com'), findsOneWidget);

    await tester.enterText(field('새 비밀번호'), 'newpass1');
    await tester.enterText(field('새 비밀번호 확인'), 'different');
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pump();
    expect(find.text('비밀번호가 서로 달라요'), findsOneWidget);

    await tester.enterText(field('새 비밀번호 확인'), 'newpass1');
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pump();
    expect(repo.calls, contains('confirm:C1:newpass1'));
    expect(find.text('비밀번호가 변경되었습니다!'), findsOneWidget);
    // 다른 탭의 "비밀번호를 잊었어요" 페이지에도 알린다.
    expect(broadcast.sent, ['a@b.com']);

    // 잠시 뒤 로그인 페이지로 저절로 넘어간다(이메일과 안내를 넘긴다).
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN email=a%40b.com&reset=done'), findsOneWidget);
  });

  testWidgets('비밀번호 재설정: 6자 미만이면 바꾸지 않는다', (tester) async {
    await pump(tester, 'mode=resetPassword&oobCode=C1');
    await tester.enterText(field('새 비밀번호'), '123');
    await tester.enterText(field('새 비밀번호 확인'), '123');
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 바꾸기'));
    await tester.pump();
    expect(find.text('비밀번호는 6자 이상이어야 해요'), findsOneWidget);
    expect(repo.calls.where((c) => c.startsWith('confirm')), isEmpty);
  });

  testWidgets('만료된 재설정 링크면 다시 요청하게 안내한다', (tester) async {
    final r = _Repo()
      ..verifyError = FirebaseAuthException(code: 'expired-action-code');
    await pump(tester, 'mode=resetPassword&oobCode=OLD', r: r);
    expect(find.text('링크가 만료됐거나 이미 사용됐어요'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '재설정 메일 다시 받기'));
    await tester.pumpAndSettle();
    expect(find.text('RESET'), findsOneWidget);
  });

  testWidgets('이메일 인증: 링크를 열면 바로 인증하고 완료를 보여 준다', (tester) async {
    await pump(tester, 'mode=verifyEmail&oobCode=V1');
    expect(repo.calls, containsAllInOrder(['apply:V1', 'refresh']));
    expect(find.text('이메일 인증 완료'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'MeetDocs 시작하기'), findsOneWidget);
  });

  testWidgets('이메일 인증 링크가 잘못됐으면 알려 준다', (tester) async {
    final r = _Repo()
      ..applyError = FirebaseAuthException(code: 'invalid-action-code');
    await pump(tester, 'mode=verifyEmail&oobCode=BAD', r: r);
    expect(find.text('링크가 만료됐거나 이미 사용됐어요'), findsOneWidget);
  });

  testWidgets('코드 없이 열리면(예전 메일의 "계속" 버튼) 로그인으로 보낸다', (tester) async {
    await pump(tester, '');
    await tester.pumpAndSettle();
    expect(find.textContaining('LOGIN'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });

  testWidgets('모르는 링크면 안내만 한다', (tester) async {
    await pump(tester, 'mode=somethingElse');
    expect(find.text('처리할 수 없는 링크예요'), findsOneWidget);
    expect(repo.calls, isEmpty);
  });
}
