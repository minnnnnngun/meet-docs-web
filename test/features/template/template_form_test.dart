import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/template/data/template_repository.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';
import 'package:meet_docs_web/features/template/provider/template_provider.dart';
import 'package:meet_docs_web/features/template/view/minutes_layout_preview.dart';
import 'package:meet_docs_web/features/template/view/template_screen.dart';

void main() {
  late FakeFirebaseFirestore db;

  Future<void> pumpForm(WidgetTester tester) async {
    db = FakeFirebaseFirestore();
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          templateRepositoryProvider.overrideWithValue(
            TemplateRepository(db, () => 'member@example.com'),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: TemplateFormDialog())),
      ),
    );
  }

  test('고정 양식 템플릿 이름은 참석자로 만든다', () {
    expect(fixedTemplateName(['홍길동']), '회의록 · 홍길동');
    expect(fixedTemplateName(['홍길동', '김철수', '이영희']), '회의록 · 홍길동 외 2명');
  });

  testWidgets('입력칸은 참석자 하나뿐이고 양식은 고정으로 보여 준다', (tester) async {
    await pumpForm(tester);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('섹션 추가'), findsNothing);
    // 고정 양식은 수정할 수 없는 미리보기로 보인다.
    expect(find.byType(MinutesLayoutPreview), findsOneWidget);
    expect(find.text('회의 안건'), findsOneWidget);
  });

  testWidgets('참석자가 없으면 저장하지 않는다', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('저장'));
    await tester.pump();
    expect(find.text('참석자를 한 명 이상 입력해 주세요.'), findsOneWidget);
    expect((await db.collection('templates').get()).docs, isEmpty);
  });

  testWidgets('참석자만 입력해 고정 양식 템플릿을 저장한다', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.byType(TextField), '홍길동, 김철수 , ');
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final docs = (await db.collection('templates').get()).docs;
    expect(docs, hasLength(1));
    final d = docs.single.data();
    expect(d['name'], '회의록 · 홍길동 외 1명');
    expect(d['participants'], ['홍길동', '김철수']);
    expect(d['agendaItems'], isEmpty);
    expect(Template.fromFirestore(docs.single).agendaItems, isEmpty);
  });
}
