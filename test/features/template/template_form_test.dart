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

  testWidgets('마크다운으로 양식을 직접 만들면 ## 제목이 칸으로 저장된다', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('마크다운으로 직접 만들기'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const ValueKey('template-name')),
      '주간 회의',
    );
    await tester.enterText(
      find.byKey(const ValueKey('template-markdown')),
      '## 지난주 한 일\n- 담당자별로\n## 이번 주 할 일\n## 이슈',
    );
    await tester.pump();
    // 입력하는 동안 어떤 칸이 생기는지 보여 준다.
    expect(find.text('3. 이슈'), findsOneWidget);

    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    final d = (await db.collection('templates').get()).docs.single.data();
    expect(d['name'], '주간 회의');
    expect(d['agendaItems'], ['지난주 한 일', '이번 주 할 일', '이슈']);
    expect(d['participants'], isEmpty);
    expect(d['markdown'], contains('## 이슈'));
  });

  testWidgets('마크다운에 ## 제목이 없거나 이름이 없으면 저장하지 않는다', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('마크다운으로 직접 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('template-markdown')),
      '그냥 글',
    );
    await tester.tap(find.text('저장'));
    await tester.pump();
    expect(find.text('양식 이름을 입력해 주세요.'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('template-name')), '주간');
    await tester.tap(find.text('저장'));
    await tester.pump();
    expect(find.text('## 제목을 한 개 이상 써 주세요. 각 제목이 회의록의 칸이 돼요.'), findsOneWidget);
    expect((await db.collection('templates').get()).docs, isEmpty);
  });
}
