import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:typed_data';

import 'package:meet_docs_web/features/template/data/template_repository.dart';
import 'package:meet_docs_web/features/template/model/hwp_form.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';
import 'package:meet_docs_web/features/template/provider/template_provider.dart';
import 'package:meet_docs_web/features/template/view/minutes_layout_preview.dart';
import 'package:meet_docs_web/features/template/view/template_screen.dart';

void main() {
  late FakeFirebaseFirestore db;

  Future<void> pumpForm(WidgetTester tester, {Template? editing}) async {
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
        child: MaterialApp(
          home: Scaffold(body: TemplateFormDialog(editing: editing)),
        ),
      ),
    );
  }

  test('고정 양식 템플릿 이름은 참석자로 만든다', () {
    expect(fixedTemplateName(['홍길동']), '회의록 · 홍길동');
    expect(fixedTemplateName(['홍길동', '김철수', '이영희']), '회의록 · 홍길동 외 2명');
  });

  testWidgets('입력칸은 참석자와 장소·진행자·기록자이고 양식은 고정으로 보여 준다', (tester) async {
    await pumpForm(tester);
    expect(find.byType(TextField), findsNWidgets(4));
    for (final label in ['장소', '진행자', '기록자']) {
      expect(find.byKey(ValueKey('template-role-$label')), findsOneWidget);
    }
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

  testWidgets('참석자와 장소·진행자·기록자를 입력해 고정 양식 템플릿을 저장한다', (tester) async {
    await pumpForm(tester);
    await tester.enterText(find.byType(TextField).first, '홍길동, 김철수 , ');
    await tester.enterText(
      find.byKey(const ValueKey('template-role-장소')),
      '3층 회의실',
    );
    await tester.enterText(
      find.byKey(const ValueKey('template-role-진행자')),
      '홍길동',
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final docs = (await db.collection('templates').get()).docs;
    expect(docs, hasLength(1));
    final d = docs.single.data();
    expect(d['name'], '회의록 · 홍길동 외 1명');
    expect(d['participants'], ['홍길동', '김철수']);
    expect(d['agendaItems'], isEmpty);
    final t = Template.fromFirestore(docs.single);
    expect(t.agendaItems, isEmpty);
    expect((t.place, t.host, t.recorder), ('3층 회의실', '홍길동', null));
  });

  testWidgets('마크다운으로 양식을 직접 만들면 ## 제목이 칸으로 저장된다', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('마크다운'));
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
    await tester.tap(find.text('마크다운'));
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

  testWidgets('HWP 양식 모드에서 파일 없이 저장하면 안내한다', (tester) async {
    await pumpForm(tester);
    await tester.tap(find.text('한글(HWP) 양식'));
    await tester.pumpAndSettle();
    expect(find.text('HWP 파일 선택'), findsOneWidget);
    // v13: 양식을 올리기 전에는 고정 칸(장소·진행자·기록자)을 보이지 않는다(양식 칸에 맞춰 나온다).
    expect(find.byKey(const ValueKey('template-role-장소')), findsNothing);
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('HWP 양식 파일을 올려 주세요.'), findsOneWidget);
    expect((await db.collection('templates').get()).docs, isEmpty);
  });

  test('HWP 양식과 칸 설정을 저장하고 다시 읽는다', () async {
    final db = FakeFirebaseFirestore();
    final repo = TemplateRepository(db, () => 'member@example.com');
    await repo.create(
      name: '동아리 회의록',
      agendaItems: const [],
      participants: const [],
      hwpForm: Uint8List.fromList([1, 2, 3]),
      hwpFields: const {'일 시': HwpFieldKind.date, '장소': HwpFieldKind.none},
      place: ' 3층 회의실 ',
      host: '홍길동',
      recorder: '  ',
    );
    final t = Template.fromFirestore(
      (await db.collection('templates').get()).docs.single,
    );
    expect(t.hasHwpForm, isTrue);
    expect(t.hwpForm, [1, 2, 3]);
    expect(t.hwpFields, {'일 시': HwpFieldKind.date, '장소': HwpFieldKind.none});
    expect(t.place, '3층 회의실');
    expect(t.host, '홍길동');
    expect(t.recorder, isNull);
  });

  testWidgets('HWP 양식 칸을 내가 적을 칸과 AI·앱이 채울 칸으로 나누고, 종류를 바꾸면 옮긴다', (
    tester,
  ) async {
    await pumpForm(
      tester,
      editing: Template(
        id: 't1',
        name: '동아리 회의록',
        hwpForm: Uint8List.fromList([1, 2, 3]),
        hwpFields: const {
          '일 시': HwpFieldKind.date,
          '장 소': HwpFieldKind.place,
          '소속': HwpFieldKind.none,
          '향후 계획': HwpFieldKind.ai,
        },
        place: '3층',
        hwpDefaults: const {'소속': '앱 개발 동아리'},
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('내가 적을 칸 (2)'), findsOneWidget);
    expect(find.text('AI·앱이 채울 칸 (2)'), findsOneWidget);
    // 사람이 적는 칸은 입력칸이 있고, 저장해 둔 값이 들어 있다.
    expect(find.byKey(const ValueKey('hwp-cell-input-장 소')), findsOneWidget);
    expect(find.text('3층'), findsOneWidget);
    expect(find.text('앱 개발 동아리'), findsOneWidget);
    expect(find.byKey(const ValueKey('hwp-cell-input-향후 계획')), findsNothing);

    await db.collection('templates').doc('t1').set({'name': '동아리 회의록'});
    // '향후 계획'을 직접 적기로 바꾸면 내가 적을 칸으로 옮겨 간다.
    final menu = find.byKey(const ValueKey('hwp-field-향후 계획-ai'));
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('직접 적기').last);
    await tester.pumpAndSettle();
    expect(find.text('내가 적을 칸 (3)'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('hwp-cell-input-향후 계획')),
      '다음 달 발표',
    );
    await tester.ensureVisible(find.text('저장'));
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    final saved = (await db.collection('templates').doc('t1').get()).data();
    expect(saved?['hwpFields']?['향후 계획'], 'none');
    expect(saved?['hwpDefaults'], {'소속': '앱 개발 동아리', '향후 계획': '다음 달 발표'});
    expect(saved?['place'], '3층');
  });

  test('이미 적힌 값(날짜·시간)은 칸 이름으로 보지 않는다', () {
    expect(looksLikeFilledValue('2026년 12월 15일 (화) 19:22'), isTrue);
    expect(looksLikeFilledValue('2026. 12. 15.'), isTrue);
    expect(looksLikeFilledValue('시설과의협의사항'), isFalse);
    expect(looksLikeFilledValue('일 시'), isFalse);
  });

  test('HWP 칸 이름으로 채울 내용을 짐작한다', () {
    expect(guessHwpFieldKind('일  시'), HwpFieldKind.date);
    expect(guessHwpFieldKind('참석자'), HwpFieldKind.participants);
    expect(guessHwpFieldKind('안 건'), HwpFieldKind.agenda);
    expect(guessHwpFieldKind('회의내용'), HwpFieldKind.content);
    expect(guessHwpFieldKind('시설과의협의사항'), HwpFieldKind.summary);
    expect(guessHwpFieldKind('기타 / 알림'), HwpFieldKind.notice);
    expect(guessHwpFieldKind('결정 사항'), HwpFieldKind.decisions);
    expect(guessHwpFieldKind('장 소'), HwpFieldKind.place);
    expect(guessHwpFieldKind('진행자'), HwpFieldKind.host);
    expect(guessHwpFieldKind('기록자'), HwpFieldKind.recorder);
    // v11: 규칙으로 모르는 칸은 AI가 칸 이름에 맞게 쓴다.
    expect(guessHwpFieldKind('비고'), HwpFieldKind.ai);
  });

  testWidgets('템플릿 수정: 기존 값이 채워지고 저장하면 같은 문서를 고친다', (tester) async {
    db = FakeFirebaseFirestore();
    final repo = TemplateRepository(db, () => 'member@example.com');
    final id = await repo.create(
      name: '주간',
      agendaItems: const ['예산'],
      participants: const ['홍길동'],
      markdown: '## 예산',
      place: '3층',
      host: '홍길동',
    );
    final t = Template.fromFirestore(await db.doc('templates/$id').get());
    tester.view.physicalSize = const Size(1200, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [templateRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          home: Scaffold(body: TemplateFormDialog(editing: t)),
        ),
      ),
    );

    expect(find.text('템플릿 수정'), findsOneWidget);
    expect(find.text('3층'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('template-role-장소')), '');
    await tester.enterText(
      find.byKey(const ValueKey('template-role-기록자')),
      '김철수',
    );
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();

    final docs = (await db.collection('templates').get()).docs;
    expect(docs, hasLength(1));
    final saved = Template.fromFirestore(docs.single);
    expect(saved.name, '주간');
    expect(saved.markdown, '## 예산');
    expect((saved.place, saved.host, saved.recorder), (null, '홍길동', '김철수'));
    expect(docs.single.data()['createdBy'], 'member@example.com');
  });
}
