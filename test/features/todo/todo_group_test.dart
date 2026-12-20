// v6 (2026-12-16): 새 파일. 남은 할 일을 회의별로 묶어 보여 주는 테스트.
// v10 (2026-12-21): 할 일 검색 테스트를 더했다.
// v7 (2026-12-16): 회의록 버튼 위치와 '모두 완료'(되돌리기) 테스트를 더했다.
import 'dart:async';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';
import 'package:meet_docs_web/features/processing/processing_provider.dart';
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

  Future<FakeFirebaseFirestore> pumpWith(
    WidgetTester tester,
    Stream<List<TodoEntry>> todos,
  ) async {
    tester.view.physicalSize = const Size(1600, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = FakeFirebaseFirestore();
    await db.doc('meetings/M1').set({'title': 'M1 회의'});
    await db.doc('meetings/M1/agendaItems/a').set({
      'agenda': '안건',
      'order': 0,
      'actionItems': ['t0', 't1'],
      'actionChecked': [false, false],
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          todosProvider.overrideWith((ref) => todos),
          meetingRepositoryProvider.overrideWithValue(
            MeetingRepository(db, () => 'member@example.com'),
          ),
        ],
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
    return db;
  }

  TodoEntry item(int i, {bool checked = false}) => TodoEntry(
    meetingId: 'M1',
    meetingTitle: 'M1 회의',
    meetingCreatedAt: DateTime(2026, 12, 1),
    agendaItemId: 'a',
    agenda: '안건',
    index: i,
    text: 't$i',
    checked: checked,
  );

  testWidgets('회의록·모두 완료 버튼은 제목 줄 오른쪽 끝에 붙는다', (tester) async {
    await pumpWith(tester, Stream.value([item(0), item(1)]));
    final row = tester.getRect(
      find.byKey(const ValueKey('todo-group-toggle-M1')),
    );
    final button = tester.getRect(find.widgetWithText(TextButton, '회의록'));
    expect(row.right - button.right, lessThan(4));
  });

  testWidgets('모두 완료: 회의의 할 일을 한 번에 체크하고, 되돌릴 수 있다', (tester) async {
    final todos = StreamController<List<TodoEntry>>();
    addTearDown(todos.close);
    todos.add([item(0), item(1)]);
    final db = await pumpWith(tester, todos.stream);
    await tester.tap(find.byKey(const ValueKey('todo-group-check-all-M1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // 다 끝내면 묶음이 목록에서 사라진다. 그래도 되돌리기는 된다.
    todos.add([item(0, checked: true), item(1, checked: true)]);
    await tester.pump();
    expect(find.byKey(const ValueKey('todo-group-M1')), findsNothing);
    var doc = await db.doc('meetings/M1/agendaItems/a').get();
    expect(doc['actionChecked'], [true, true]);
    expect(find.text('할 일 2개를 완료했어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // 알림이 다 나타날 때까지
    await tester.tap(find.text('되돌리기'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    doc = await db.doc('meetings/M1/agendaItems/a').get();
    expect(doc['actionChecked'], [false, false]);
  });

  test('할 일 검색: 할 일·안건·회의 제목에서, 단어를 모두 포함한 것만', () {
    final list = [
      todo('A', 1, '서버 점검'),
      todo('B', 2, '견적 받기'),
      todo('C', 3, '서버 견적'),
    ];
    expect(filterTodos(list, '서버').map((t) => t.text), ['서버 점검', '서버 견적']);
    expect(filterTodos(list, '서버 견적').map((t) => t.text), ['서버 견적']);
    expect(filterTodos(list, 'b 회의').map((t) => t.text), ['견적 받기']);
    expect(filterTodos(list, '  '), list);
  });

  testWidgets('할 일 검색창: 찾은 개수를 보여 주고, 없으면 안내한다', (tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final todos = [
      for (var d = 1; d <= 5; d++) todo('M$d', d, '할일$d'),
      todo('M1', 1, '서버 점검', checked: true),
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

    // 가장 오래된 회의(M1)는 원래 접혀 있지만, 검색하면 펼쳐진다.
    await tester.enterText(find.byKey(const ValueKey('todo-search')), '할일1');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('검색 결과: 남은 할 일 1개 · 한 일 0개'), findsOneWidget);
    // 검색창 글자 + 찾은 할 일 한 줄.
    expect(find.text('할일1'), findsNWidgets(2));
    expect(find.text('할일2'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('todo-search')), '없는말');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byKey(const ValueKey('todo-search-empty')), findsOneWidget);
  });
}
