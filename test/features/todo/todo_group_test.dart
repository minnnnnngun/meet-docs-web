// v6 (2026-12-16): 새 파일. 남은 할 일을 회의별로 묶어 보여 주는 테스트.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/todo/model/todo_entry.dart';
import 'package:meet_docs_web/features/todo/view/todo_screen.dart';

TodoEntry todo(String meeting, int day, String text, {bool checked = false}) =>
    TodoEntry(
      meetingId: meeting,
      meetingTitle: '$meeting 회의',
      meetingCreatedAt: DateTime(2026, 12, day),
      agendaItemId: 'a',
      agenda: '안건',
      index: 0,
      text: text,
      checked: checked,
    );

void main() {
  test('회의별로 묶고 최근 회의부터, 회의 안에서는 원래 순서', () {
    final groups = groupByMeeting([
      todo('A', 1, 'a1'),
      todo('B', 5, 'b1'),
      todo('A', 1, 'a2'),
    ]);
    expect(groups.map((g) => g.meetingId), ['B', 'A']);
    expect(groups.last.entries.map((e) => e.text), ['a1', 'a2']);
  });

  testWidgets('최근 3개 회의만 펼쳐 두고, 나머지는 눌러서 펼친다', (tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final todos = [
      for (var d = 1; d <= 4; d++) todo('M$d', d, '할일$d'),
      todo('M4', 4, '할일4-2'),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [todosProvider.overrideWith((ref) => Stream.value(todos))],
        child: MaterialApp.router(
          theme: workspaceTheme(),
          routerConfig: GoRouter(
            initialLocation: '/todo',
            routes: [
              GoRoute(path: '/todo', builder: (_, _) => const TodoScreen()),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('M4 회의'), findsOneWidget);
    expect(find.text('2개 남음'), findsOneWidget);
    for (final t in ['할일4', '할일4-2', '할일3', '할일2']) {
      expect(find.text(t), findsOneWidget);
    }
    // 가장 오래된 회의는 접혀 있다.
    expect(find.text('M1 회의'), findsOneWidget);
    expect(find.text('할일1'), findsNothing);
    await tester.tap(find.text('M1 회의'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('할일1'), findsOneWidget);
  });
}
