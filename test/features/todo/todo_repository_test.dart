import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/firebase/data_scope.dart';
import 'package:meet_docs_web/features/todo/data/todo_repository.dart';

void main() {
  test('회의별 할 일을 펼치고 체크를 반영하며 부모 없는 항목은 뺀다', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('meetings/old').set({
      'title': '지난 회의',
      'createdAt': Timestamp.fromDate(DateTime(2026, 1, 1)),
    });
    await db.doc('meetings/new').set({
      'title': '이번 회의',
      'createdAt': Timestamp.fromDate(DateTime(2026, 2, 1)),
    });
    await db.doc('meetings/old/agendaItems/a').set({
      'agenda': '예산',
      'actionItems': ['견적 받기', '보고'],
      'actionChecked': [true],
    });
    await db.doc('meetings/new/agendaItems/b').set({
      'agenda': '배포',
      'actionItems': ['점검'],
    });
    await db.doc('meetings/gone/agendaItems/c').set({
      'agenda': '삭제됨',
      'actionItems': ['남으면 안 됨'],
    });

    final list = await TodoRepository(db).watchAll().first;

    expect(list.map((t) => t.text), ['점검', '견적 받기', '보고']);
    expect(list.map((t) => t.checked), [false, true, false]);
    expect(list.first.meetingTitle, '이번 회의');
    expect(list[2].index, 1);
    expect(list[2].agendaItemId, 'a');
    expect(list[2].meetingId, 'old');
  });

  test('게스트는 자기 공간의 할 일만 모은다', () async {
    final db = FakeFirebaseFirestore();
    await db.doc('meetings/team').set({'title': '팀 회의'});
    await db.doc('meetings/team/agendaItems/a').set({
      'agenda': '팀',
      'actionItems': ['팀 할 일'],
    });
    await db.doc('users/u3/meetings/g').set({'title': '내 회의'});
    await db.doc('users/u3/meetings/g/agendaItems/b').set({
      'agenda': '나',
      'actionItems': ['내 할 일'],
    });

    final guest = await TodoRepository(
      db,
      scope: const DataScope.guest('u3'),
    ).watchAll().first;
    expect(guest.map((t) => t.text), ['내 할 일']);

    final team = await TodoRepository(db).watchAll().first;
    expect(team.map((t) => t.text), ['팀 할 일']);
  });

  test('회의가 없으면 빈 목록', () async {
    expect(
      await TodoRepository(FakeFirebaseFirestore()).watchAll().first,
      isEmpty,
    );
  });
}
