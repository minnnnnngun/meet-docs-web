import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/router/auth_redirect.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/core/utils/auth_broadcast.dart';
import 'package:meet_docs_web/features/auth/view/password_changed_screen.dart';

class _FakeBroadcast implements AuthBroadcast {
  final sent = <String>[];
  @override
  Stream<String> get passwordResets => const Stream.empty();
  @override
  void announcePasswordReset(String email) => sent.add(email);
  @override
  void dispose() {}
}

void main() {
  testWidgets('열리면 처음 창에 알리고, 로그인 화면이 아니라 완료 안내만 보여 준다', (tester) async {
    tester.view.physicalSize = const Size(1440, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final b = _FakeBroadcast();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [authBroadcastProvider.overrideWithValue(b)],
        child: MaterialApp.router(
          theme: workspaceTheme(),
          routerConfig: GoRouter(
            initialLocation: '$passwordChangedPath?email=a%40b.com',
            routes: [
              GoRoute(
                path: passwordChangedPath,
                builder: (_, s) => PasswordChangedScreen(
                  email: s.uri.queryParameters['email'],
                ),
              ),
              GoRoute(
                path: loginPath,
                builder: (_, s) => Scaffold(body: Text('LOGIN ${s.uri.query}')),
              ),
            ],
          ),
        ),
      ),
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(b.sent, ['a@b.com']);
    expect(find.text('비밀번호가 변경되었습니다!'), findsOneWidget);
    expect(find.textContaining('이 창은 닫아도 돼요'), findsOneWidget);
    expect(find.textContaining('LOGIN'), findsNothing);

    // 다른 기기에서 연 경우를 위해 여기서 로그인할 수도 있다.
    await tester.tap(find.text('이 창에서 로그인하기'));
    await tester.pumpAndSettle();
    expect(find.text('LOGIN email=a%40b.com&reset=done'), findsOneWidget);
  });
}
