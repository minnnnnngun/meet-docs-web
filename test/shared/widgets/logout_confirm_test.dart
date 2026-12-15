import 'dart:typed_data';

import 'package:firebase_auth_mocks/firebase_auth_mocks.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/firebase/firebase_providers.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/processing/audio/audio_cache.dart';
import 'package:meet_docs_web/shared/widgets/sidebar.dart';

void main() {
  late MockFirebaseAuth auth;
  late MemoryAudioCache cache;

  Future<void> openLogout(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 900);
    addTearDown(tester.view.reset);
    cache = MemoryAudioCache();
    await cache.put('m1', Uint8List.fromList([1, 2, 3]), 'a.mp3');
    auth = MockFirebaseAuth(
      signedIn: true,
      mockUser: MockUser(email: 'member@example.com', uid: 'u1'),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) =>
              const WorkspaceScaffold(title: '홈', body: Text('본문')),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          firebaseAuthProvider.overrideWithValue(auth),
          audioCacheProvider.overrideWithValue(cache),
        ],
        child: MaterialApp.router(
          theme: workspaceTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
  }

  testWidgets('로그아웃을 누르면 바로 나가지 않고 확인 창을 띄운다', (tester) async {
    await openLogout(tester);
    expect(find.text('로그아웃할까요?'), findsOneWidget);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets('취소하면 로그인 상태를 유지한다', (tester) async {
    await openLogout(tester);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(find.text('로그아웃할까요?'), findsNothing);
    expect(auth.currentUser, isNotNull);
  });

  testWidgets('확인 창의 로그아웃을 누르면 로그아웃한다', (tester) async {
    await openLogout(tester);
    // 사이드바 메뉴와 확인 창 버튼 둘 다 '로그아웃' — 창 버튼(나중에 그려짐)을 누른다.
    expect(find.text('로그아웃'), findsNWidgets(2));
    await tester.tap(find.text('로그아웃').last);
    await tester.pumpAndSettle();
    expect(auth.currentUser, isNull);
  });

  testWidgets('로그아웃하면 브라우저에 보관한 녹음도 지운다(공용 PC 대비)', (tester) async {
    await openLogout(tester);
    await tester.tap(find.text('로그아웃').last);
    await tester.pumpAndSettle();
    expect(await cache.has('m1'), isFalse);
  });

  testWidgets('취소하면 보관한 녹음은 그대로', (tester) async {
    await openLogout(tester);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(await cache.has('m1'), isTrue);
  });
}
