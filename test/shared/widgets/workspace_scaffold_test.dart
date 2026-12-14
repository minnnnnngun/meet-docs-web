import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/shared/widgets/sidebar.dart';

void main() {
  for (final width in [320.0, 1440.0]) {
    testWidgets('$width px에서 확대된 탐색 메뉴로 이동한다', (tester) async {
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(width, 820);
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) =>
                const WorkspaceScaffold(title: '홈', body: Text('홈 본문')),
          ),
          GoRoute(
            path: '/history',
            builder: (_, _) =>
                const WorkspaceScaffold(title: '회의록 기록', body: Text('회의록 목록')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp.router(
            theme: workspaceTheme(),
            routerConfig: router,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.25)),
              child: child!,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (width == 320) {
        expect(find.text('회의록 기록'), findsNothing);
        await tester.tap(find.byType(DrawerButton));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text('회의록 기록'));
      await tester.pumpAndSettle();
      expect(find.text('회의록 목록'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
