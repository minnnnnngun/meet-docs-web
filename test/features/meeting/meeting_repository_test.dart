import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/data/meeting_repository.dart';
import 'package:meet_docs_web/core/firebase/data_scope.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';

void main() {
  late FakeFirebaseFirestore db;
  late MeetingRepository repo;

  setUp(() {
    db = FakeFirebaseFirestore();
    repo = MeetingRepository(db, () => 'member@example.com');
  });

  Future<String> seedMeeting() async {
    final id = await repo.create(
      title: '주간 회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );
    await db
        .doc('meetings/$id/agendaItems/i1')
        .set(
          AgendaItem(
            agenda: '배포',
            order: 1,
            actionItems: ['a', 'b', 'c'],
            actionChecked: [true],
          ).toFirestore(),
        );
    await db
        .doc('meetings/$id/agendaItems/i0')
        .set(AgendaItem(agenda: '예산', order: 0).toFirestore());
    return id;
  }

  test('create: 템플릿의 장소·진행자·기록자를 물려받고, HWP 정보를 고쳐 저장한다', () async {
    final id = await repo.create(
      title: '주간 회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
      place: '3층',
      host: '홍길동',
      recorder: ' ',
    );
    var m = Meeting.fromFirestore(await db.doc('meetings/$id').get());
    expect((m.place, m.host, m.recorder), ('3층', '홍길동', null));

    await repo.updateHwpInfo(
      id,
      place: '',
      host: '김철수',
      recorder: '이영희',
      participants: '김철수, 이영희',
    );
    m = Meeting.fromFirestore(await db.doc('meetings/$id').get());
    expect((m.place, m.host, m.recorder), (null, '김철수', '이영희'));
    expect(m.participantList, ['김철수', '이영희']);
  });

  test(
    'create: status=transcribing, sectionTitles와 templateId를 저장한다',
    () async {
      final id = await repo.create(
        title: '회의',
        audioFileName: 'a.m4a',
        templateId: 't1',
        sectionTitles: const ['예산', '일정'],
      );
      final d = (await db.doc('meetings/$id').get()).data()!;
      expect(d['status'], 'transcribing');
      expect(d['templateId'], 't1');
      expect(d['sectionTitles'], ['예산', '일정']);
      expect(d['audioFileName'], 'a.m4a');
      expect(d['createdBy'], 'member@example.com');
      expect(d['createdAt'], isNotNull);
      expect(d['updatedAt'], isNotNull);
    },
  );

  test('watch: agendaItems를 order 순으로 붙인다', () async {
    final id = await seedMeeting();
    final m = await repo.watch(id).first;
    expect(m.agendaItems.map((a) => a.agenda), ['예산', '배포']);
  });

  test('saveAgenda: 기존 안건을 교체하고 status=completed, error를 지운다', () async {
    final id = await seedMeeting();
    await repo.markFailed(id, '오류');
    await repo.saveAgenda(id, [AgendaItem(agenda: '새 안건', order: 0)]);

    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['status'], 'completed');
    expect(d.containsKey('error'), isFalse);
    final items = await db.collection('meetings/$id/agendaItems').get();
    expect(items.docs.map((e) => e['agenda']), ['새 안건']);
  });

  test('saveTranscript: rawText와 길이를 저장하고 analyzing으로 바꾼다', () async {
    final id = await seedMeeting();
    await repo.saveTranscript(
      id,
      '원문',
      durationSec: 120,
      transcribeSec: 42,
      chunks: 3,
    );
    await repo.saveAgenda(id, const [], analyzeSec: 9);
    final m = await repo.watch(id).first;
    expect(m.timings, {'transcribeSec': 42, 'chunks': 3, 'analyzeSec': 9});
    await repo.saveTranscript(id, '원문', durationSec: 120);
    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['rawText'], '원문');
    expect(d['durationSec'], 120);
    expect(d['status'], 'analyzing');
  });

  test('updateProgress: progress를 기록한다', () async {
    final id = await seedMeeting();
    await repo.updateProgress(id, done: 2, total: 5);
    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['progress'], {'done': 2, 'total': 5});
  });

  test('delete: agendaItems 하위 문서까지 지운다', () async {
    final id = await seedMeeting();
    await repo.delete(id);
    expect((await db.doc('meetings/$id').get()).exists, isFalse);
    expect(
      (await db.collection('meetings/$id/agendaItems').get()).docs,
      isEmpty,
    );
  });

  test('deleteActionItem: 체크 배열이 짧아도 같은 index를 지우고 두 배열 길이를 맞춘다', () async {
    final id = await seedMeeting();
    await repo.deleteActionItem(id, 'i1', 0, 'a');
    final d = (await db.doc('meetings/$id/agendaItems/i1').get()).data()!;
    expect(d['actionItems'], ['b', 'c']);
    expect(d['actionChecked'], [false, false]);
  });

  test('setActionChecked: 짧은 체크 배열을 늘려 해당 index를 바꾼다', () async {
    final id = await seedMeeting();
    await repo.setActionChecked(id, 'i1', 2, true, 'c');
    final d = (await db.doc('meetings/$id/agendaItems/i1').get()).data()!;
    expect(d['actionChecked'], [true, false, true]);
  });

  test('rename, updateRawText를 저장한다', () async {
    final id = await seedMeeting();
    await repo.rename(id, '새 제목');
    await repo.updateRawText(id, '고친 원문');
    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['title'], '새 제목');
    expect(d['rawText'], '고친 원문');
  });

  test('watchAll: createdAt 내림차순', () async {
    final a = await repo.create(
      title: 'A',
      audioFileName: '',
      sectionTitles: const [],
    );
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final b = await repo.create(
      title: 'B',
      audioFileName: '',
      sectionTitles: const [],
    );
    final list = await repo.watchAll().first;
    expect(list.map((m) => m.id), [b, a]);
  });

  test('deleteActionItem: 인덱스가 밀렸어도 그 글자의 할 일을 지운다', () async {
    final id = await seedMeeting(); // ['a', 'b', 'c']
    await repo.deleteActionItem(id, 'i1', 0, 'a');
    // 화면은 아직 옛 목록 기준 index 1('b')을 지우려 한다.
    await repo.deleteActionItem(id, 'i1', 1, 'b');
    final d = (await db.doc('meetings/$id/agendaItems/i1').get()).data()!;
    expect(d['actionItems'], ['c']);
  });

  test('deleteActionItem: 이미 지워진 할 일이면 아무것도 지우지 않는다', () async {
    final id = await seedMeeting();
    await repo.deleteActionItem(id, 'i1', 0, 'a');
    await repo.deleteActionItem(id, 'i1', 0, 'a');
    final d = (await db.doc('meetings/$id/agendaItems/i1').get()).data()!;
    expect(d['actionItems'], ['b', 'c']);
  });

  test('setActionChecked: 인덱스가 밀렸어도 그 글자의 할 일을 체크한다', () async {
    final id = await seedMeeting();
    await repo.deleteActionItem(id, 'i1', 0, 'a'); // ['b', 'c']
    await repo.setActionChecked(id, 'i1', 2, true, 'c');
    final d = (await db.doc('meetings/$id/agendaItems/i1').get()).data()!;
    expect(d['actionChecked'], [false, true]);
  });

  test('create: 참석자를 저장하고 회의에서 목록으로 읽는다', () async {
    final id = await repo.create(
      title: '회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
      participants: const ['홍길동', '김철수'],
    );
    final m = await repo.watch(id).first;
    expect(m.participants, '홍길동, 김철수');
    expect(m.participantList, ['홍길동', '김철수']);
  });

  group('게스트 공간', () {
    late MeetingRepository guest;
    final now = DateTime.utc(2026, 12, 14, 3);

    setUp(() {
      guest = MeetingRepository(
        db,
        () => 'guest@example.com',
        scope: const DataScope.guest('u3'),
        now: () => now,
      );
    });

    Future<String> make() => guest.create(
      title: '체험',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );

    test('회의는 users/{uid}/meetings에 만들고 오늘 사용량을 1 올린다', () async {
      final id = await make();
      expect((await db.doc('users/u3/meetings/$id').get()).exists, isTrue);
      expect((await db.doc('meetings/$id').get()).exists, isFalse);
      final usage = await db.doc('users/u3/usage/${usageDayKey(now)}').get();
      expect(usage.data(), {'count': 1});
      expect(await guest.watchTodayUsage().first, 1);
    });

    test('회의 ID는 "날짜번호-몇번째"(보안 규칙이 요구하는 형식)', () async {
      final day = usageDayKey(now);
      expect(await make(), '$day-1');
      expect(await make(), '$day-2');
    });

    test('하루 3건을 넘기면 안내 문구로 막고 회의를 만들지 않는다', () async {
      await make();
      await make();
      await make();
      await expectLater(
        make(),
        throwsA(
          isA<UserFacingException>().having(
            (e) => e.message,
            'message',
            contains('3건'),
          ),
        ),
      );
      expect((await db.collection('users/u3/meetings').get()).size, 3);
    });

    test('팀원 회의 생성은 사용량을 쓰지 않는다', () async {
      await repo.create(
        title: 't',
        audioFileName: 'a',
        sectionTitles: const [],
      );
      expect((await db.collection('users').get()).size, 0);
    });
  });

  test('지워진 회의를 보고 있으면 찾을 수 없다고 알린다', () async {
    final db = FakeFirebaseFirestore();
    final repo = MeetingRepository(db, () => 'member@example.com');
    final id = await repo.create(
      title: '회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
    );
    await repo.delete(id);
    await expectLater(
      repo.watch(id),
      emitsError(
        isA<UserFacingException>().having(
          (e) => e.message,
          'message',
          contains('찾을 수 없는 회의록'),
        ),
      ),
    );
  });

  test('updateAgenda: 있는 안건은 같은 id로 고치고, 새 안건은 추가, 빠진 안건은 지운다', () async {
    final id = await seedMeeting();
    await repo.updateAgenda(id, [
      AgendaItem(id: 'i1', agenda: '배포 수정', order: 0, decision: '확정'),
      AgendaItem(agenda: '새 안건', order: 1),
    ]);
    final docs =
        (await db.collection('meetings/$id/agendaItems').orderBy('order').get())
            .docs;
    expect(docs.map((d) => d.data()['agenda']), ['배포 수정', '새 안건']);
    expect(docs.first.id, 'i1');
    expect(docs.first.data()['decision'], '확정');
    expect(docs.any((d) => d.id == 'i0'), isFalse);
    final meeting = (await db.doc('meetings/$id').get()).data()!;
    expect(meeting['editedAt'], isNotNull);
  });

  test('watchAllWithAgenda: 최근 회의 먼저, 안건을 order 순으로 붙인다', () async {
    final id = await seedMeeting();
    final list = await repo.watchAllWithAgenda().first;
    expect(list.single.id, id);
    expect(list.single.agendaItems.map((i) => i.agenda), ['예산', '배포']);
  });

  test('watchAllWithAgenda: 회의가 없으면 빈 목록', () async {
    expect(await repo.watchAllWithAgenda().first, isEmpty);
  });

  test('applyTemplate: 양식과 안건 칸을 바꾸고, 빈 칸만 양식 값으로 채운다', () async {
    final id = await repo.create(
      title: '주간 회의',
      audioFileName: 'a.mp3',
      sectionTitles: const [],
      host: '이미 적은 진행자',
    );
    final before = Meeting.fromFirestore(await db.doc('meetings/$id').get());
    await repo.applyTemplate(
      before,
      templateId: 't1',
      sectionTitles: const ['진행 상황'],
      participants: const ['홍길동', ' '],
      place: '3층',
      host: '양식 진행자',
    );
    final d = (await db.doc('meetings/$id').get()).data()!;
    expect(d['templateId'], 't1');
    expect(d['sectionTitles'], ['진행 상황']);
    expect(d['participants'], '홍길동');
    expect(d['place'], '3층');
    expect(d['host'], '이미 적은 진행자');
    expect(d.containsKey('recorder'), isFalse);
  });
}
