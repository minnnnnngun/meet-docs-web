import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/data_scope.dart';
import 'package:meet_docs_web/features/glossary/glossary_repository.dart';
import 'package:meet_docs_web/features/glossary/glossary_card.dart';

void main() {
  test('normalizeTerms: 최대 200개까지만 남긴다(보안 규칙 한도)', () {
    final many = [for (var i = 0; i < 250; i++) 't$i'];
    final out = normalizeTerms(many);
    expect(out.length, 200);
    expect(out.first, 't0');
    expect(out.last, 't199');
  });

  test('normalizeTerms: 공백 정리, 빈 값·중복 제거, 순서 유지', () {
    expect(normalizeTerms([' MeetDocs ', '', '구즉', 'MeetDocs', '  ']), [
      'MeetDocs',
      '구즉',
    ]);
  });

  test('팀은 settings/glossary, 게스트는 users/{uid}/settings/glossary', () async {
    final db = FakeFirebaseFirestore();
    await GlossaryRepository(db).save(['팀']);
    await GlossaryRepository(
      db,
      scope: const DataScope.guest('u3'),
    ).save(['나']);
    expect((await db.doc('settings/glossary').get()).data(), {
      'terms': ['팀'],
    });
    expect(
      await GlossaryRepository(db, scope: const DataScope.guest('u3')).load(),
      ['나'],
    );
    expect(await GlossaryRepository(FakeFirebaseFirestore()).load(), isEmpty);
  });

  testWidgets('용어를 쉼표로 여러 개 추가하고 지울 수 있다', (tester) async {
    final db = FakeFirebaseFirestore();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          glossaryRepositoryProvider.overrideWithValue(GlossaryRepository(db)),
        ],
        child: const MaterialApp(home: Scaffold(body: GlossaryCard())),
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'MeetDocs, 구즉');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump();
    expect((await db.doc('settings/glossary').get()).data()?['terms'], [
      'MeetDocs',
      '구즉',
    ]);
    expect(find.text('구즉'), findsOneWidget);

    await tester.tap(find.byTooltip('구즉 지우기'));
    await tester.pump();
    await tester.pump();
    expect((await db.doc('settings/glossary').get()).data()?['terms'], [
      'MeetDocs',
    ]);
  });
}
