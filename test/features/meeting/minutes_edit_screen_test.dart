import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/view/minutes_edit_screen.dart';
import 'package:meet_docs_web/features/processing/processing_provider.dart';

void main() {
  late FakeFirebaseFirestore db;
  late MeetingRepository repo;
  late String id;

  setUp(() async {
    db = FakeFirebaseFirestore();
    repo = MeetingRepository(db, () => 'member@example.com');
    id = await repo.create(
      title: '주간 회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );
    await db
        .doc('meetings/$id/agendaItems/i0')
        .set(
          AgendaItem(
            agenda: '안건 2',
            order: 0,
            decision: '옛 결론',
            actionItems: ['서버 확인'],
            actionChecked: [true],
          ).toFirestore(),
        );
  });

  Future<GoRouter> pump(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final router = GoRouter(
      initialLocation: '/edit/$id',
      routes: [
        GoRoute(
          path: '/edit/:id',
          builder: (_, s) =>
              MinutesEditScreen(meetingId: s.pathParameters['id']!),
        ),
        GoRoute(path: '/detail/:id', builder: (_, _) => const Text('상세')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [meetingRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<List<Map<String, dynamic>>> saved() async =>
      (await db.collection('meetings/$id/agendaItems').orderBy('order').get())
          .docs
          .map((d) => {'id': d.id, ...d.data()})
          .toList();

  testWidgets('제목과 결론을 고쳐 저장하면 같은 안건이 바뀌고 체크는 유지된다', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, '안건 2'), '서버 컴퓨터 도입');
    await tester.enterText(
      find.widgetWithText(TextField, '옛 결론'),
      '구직 컴퓨터로 확정',
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final items = await saved();
    expect(items, hasLength(1));
    expect(items.single['id'], 'i0');
    expect(items.single['agenda'], '서버 컴퓨터 도입');
    expect(items.single['decision'], '구직 컴퓨터로 확정');
    expect(items.single['actionChecked'], [true]);
    expect(find.text('상세'), findsOneWidget);
  });

  testWidgets('안건 추가와 삭제가 저장된다', (tester) async {
    await pump(tester);
    await tester.tap(find.text('안건 추가'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, '새 안건 제목').last,
      '다음 방문',
    );
    await tester.tap(find.byTooltip('이 안건 삭제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final items = await saved();
    expect(items.map((i) => i['agenda']), ['다음 방문']);
  });

  testWidgets('제목이 빈 안건이 있으면 저장하지 않고 알린다', (tester) async {
    await pump(tester);
    await tester.enterText(find.widgetWithText(TextField, '안건 2'), '');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    expect(find.text('제목이 빈 안건이 있습니다.'), findsOneWidget);
    expect((await saved()).single['agenda'], '안건 2');
  });

  testWidgets('아무것도 고치지 않으면 저장 버튼이 꺼져 있다', (tester) async {
    await pump(tester);
    FilledButton save() => tester.widget<FilledButton>(
      find.ancestor(of: find.text('저장'), matching: find.byType(FilledButton)),
    );
    expect(save().onPressed, isNull);
    await tester.enterText(find.widgetWithText(TextField, '옛 결론'), '새 결론');
    await tester.pump();
    expect(save().onPressed, isNotNull);
  });
}
