import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/data_scope.dart';
import 'package:meet_docs_web/features/template/data/template_repository.dart';

void main() {
  test('create는 참석자를 목록으로 저장하고 watchAll로 읽힌다, delete로 지운다', () async {
    final db = FakeFirebaseFirestore();
    final repo = TemplateRepository(db, () => 'member@example.com');
    final id = await repo.create(
      name: '주간',
      description: null,
      agendaItems: const ['예산'],
      participants: const ['민건', '수진'],
    );

    final d = (await db.doc('templates/$id').get()).data()!;
    expect(d['participants'], ['민건', '수진']);
    final list = await repo.watchAll().first;
    expect(list.single.agendaItems, ['예산']);

    await repo.delete(id);
    expect((await db.doc('templates/$id').get()).exists, isFalse);
  });

  test('게스트 템플릿은 users/{uid}/templates에 저장하고 자기 것만 본다', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('templates/team').set({
      'name': '팀 양식',
      'createdAt': DateTime(2026),
    });
    final repo = TemplateRepository(
      db,
      () => 'g@example.com',
      scope: const DataScope.guest('u3'),
    );
    final id = await repo.create(
      name: '내 양식',
      agendaItems: const [],
      participants: const ['나'],
    );
    expect((await db.doc('users/u3/templates/$id').get()).exists, isTrue);
    expect((await repo.watchAll().first).map((t) => t.name), ['내 양식']);
  });
}
