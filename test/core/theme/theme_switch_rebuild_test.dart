import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/theme/theme_mode_provider.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/main.dart';
import 'package:meet_docs_web/core/router/app_router.dart';

class _Store implements ThemeStore {
  String? v;
  @override
  String? read() => v;
  @override
  void write(String value) => v = value;
}

/// 전역 색(WorkspaceColors)만 읽는 const 위젯. 사이드바 로고와 같은 경우.
class _Probe extends StatelessWidget {
  const _Probe();
  @override
  Widget build(BuildContext context) =>
      Text('probe', style: TextStyle(color: WorkspaceColors.ink));
}

void main() {
  testWidgets('테마를 바꾸면 전역 색만 쓰는 const 위젯도 새 색으로 그린다', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => const Scaffold(body: _Probe()),
        ),
      ],
    );
    addTearDown(router.dispose);
    final container = ProviderContainer(
      overrides: [
        themeStoreProvider.overrideWithValue(_Store()),
        routerProvider.overrideWithValue(router),
      ],
    );
    addTearDown(container.dispose);
    addTearDown(() => workspaceTheme(dark: false));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MeetDocsApp(),
      ),
    );
    await tester.pumpAndSettle();
    Color ink() =>
        tester.widget<Text>(find.text('probe')).style!.color!;
    expect(ink(), WorkspaceColors.ink);
    final before = ink();

    container.read(themeModeProvider.notifier).toggle();
    await tester.pumpAndSettle();
    expect(ink(), isNot(before));
    expect(ink(), WorkspaceColors.ink);
  });
}
