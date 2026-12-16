import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';

void main() {
  late FakeFirebaseFirestore db;

  setUp(() => db = FakeFirebaseFirestore());

  Future<DocumentSnapshot<Map<String, dynamic>>> put(
    String path,
    Map<String, dynamic> data,
  ) async {
    await db.doc(path).set(data);
    return db.doc(path).get();
  }

  group('Meeting.fromFirestore', () {
    test('status 문자열을 MeetingStatus로 바꾸고 모르는 값은 failed로 본다', () async {
      final ok = Meeting.fromFirestore(
        await put('meetings/a', {
          'title': '기술 스택',
          'status': 'analyzing',
          'audioFileName': 'a.mp3',
          'createdAt': Timestamp.fromDate(DateTime(2026, 8, 20)),
        }),
      );
      final unknown = Meeting.fromFirestore(
        await put('meetings/b', {'title': 't', 'status': 'recording'}),
      );

      expect(ok.id, 'a');
      expect(ok.title, '기술 스택');
      expect(ok.status, MeetingStatus.analyzing);
      expect(ok.audioFileName, 'a.mp3');
      expect(ok.createdAt, DateTime(2026, 8, 20));
      expect(unknown.status, MeetingStatus.failed);
    });

    test('progress, sectionTitles, error를 읽는다', () async {
      final m = Meeting.fromFirestore(
        await put('meetings/a', {
          'title': 't',
          'status': 'transcribing',
          'progress': {'done': 2, 'total': 5},
          'sectionTitles': ['예산', '일정'],
          'error': '오류',
        }),
      );

      expect(m.progress, (done: 2, total: 5));
      expect(m.sectionTitles, ['예산', '일정']);
      expect(m.error, '오류');
    });

    test('createdAt이 아직 없으면(서버 시간 대기) 지금 시각으로 본다', () async {
      final m = Meeting.fromFirestore(
        await put('meetings/a', {'title': 't', 'status': 'transcribing'}),
      );

      expect(
        DateTime.now().difference(m.createdAt).inSeconds.abs() < 5,
        isTrue,
      );
    });
  });

  group('Meeting.isStalled', () {
    final now = DateTime(2026, 12, 13, 12);
    Meeting meeting(MeetingStatus status, DateTime? updatedAt) => Meeting(
      id: 'a',
      title: 't',
      status: status,
      createdAt: now,
      updatedAt: updatedAt,
    );

    test('처리 중이고 11분 동안 갱신이 없으면 중단된 것으로 본다', () {
      final at = now.subtract(const Duration(minutes: 11));
      expect(meeting(MeetingStatus.transcribing, at).isStalled(now), isTrue);
      expect(meeting(MeetingStatus.analyzing, at).isStalled(now), isTrue);
    });

    test('9분 전에 갱신됐으면 중단이 아니다', () {
      final at = now.subtract(const Duration(minutes: 9));
      expect(meeting(MeetingStatus.transcribing, at).isStalled(now), isFalse);
    });

    test('완료·실패한 회의는 중단으로 보지 않는다', () {
      final at = now.subtract(const Duration(hours: 3));
      expect(meeting(MeetingStatus.completed, at).isStalled(now), isFalse);
      expect(meeting(MeetingStatus.failed, at).isStalled(now), isFalse);
    });
  });

  group('AgendaItem', () {
    test('체크 배열이 할 일보다 짧으면 나머지는 체크 안 됨', () {
      final item = AgendaItem(
        agenda: 'x',
        order: 0,
        actionItems: ['a', 'b', 'c'],
        actionChecked: [true],
      );
      expect(item.isActionChecked(0), isTrue);
      expect(item.isActionChecked(1), isFalse);
      expect(item.isActionChecked(5), isFalse);
    });

    test('toFirestore → fromFirestore 왕복 시 필드를 보존한다', () async {
      final item = AgendaItem(
        agenda: '배포',
        order: 2,
        content: '내용',
        discussions: ['논의'],
        speakerPoints: ['A: 발언'],
        decision: '금요일',
        completedItems: ['한 일'],
        actionItems: ['할 일'],
        actionChecked: [true],
      );
      final read = AgendaItem.fromFirestore(
        await put('meetings/a/agendaItems/i1', item.toFirestore()),
      );

      expect(read.id, 'i1');
      expect(read.agenda, '배포');
      expect(read.order, 2);
      expect(read.content, '내용');
      expect(read.discussions, ['논의']);
      expect(read.speakerPoints, ['A: 발언']);
      expect(read.decision, '금요일');
      expect(read.completedItems, ['한 일']);
      expect(read.actionItems, ['할 일']);
      expect(read.actionChecked, [true]);
    });

    test('빠지거나 배열이 아닌 목록 필드는 빈 목록으로 본다', () async {
      final read = AgendaItem.fromFirestore(
        await put('meetings/a/agendaItems/i1', {'discussions': 'x'}),
      );
      expect(read.agenda, '');
      expect(read.discussions, isEmpty);
      expect(read.actionItems, isEmpty);
    });
  });

  group('Template.fromFirestore', () {
    test('안건과 참석자 목록을 읽고 빈 안건은 버린다', () async {
      final t = Template.fromFirestore(
        await put('templates/t1', {
          'name': '주간 회의',
          'agendaItems': ['예산', ''],
          'participants': ['민건', '수진'],
        }),
      );
      expect(t.id, 't1');
      expect(t.name, '주간 회의');
      expect(t.agendaItems, ['예산']);
      expect(t.participants, ['민건', '수진']);
    });
  });

  group('cleanAgendaTitle', () {
    test('"안건 N:" 같은 번호 머리말을 뗀다', () {
      for (final raw in [
        '안건 1: 기관 서버 도입',
        '안건1 - 기관 서버 도입',
        '안건 2. 기관 서버 도입',
        '[안건 3] 기관 서버 도입',
        '1. 기관 서버 도입',
        '2) 기관 서버 도입',
        '  안건 1 : 기관 서버 도입 ',
      ]) {
        expect(cleanAgendaTitle(raw), '기관 서버 도입', reason: raw);
      }
    });

    test('머리말만 있거나 번호가 제목의 일부면 그대로 둔다', () {
      expect(cleanAgendaTitle('안건 3'), '안건 3');
      expect(cleanAgendaTitle('2026년 예산'), '2026년 예산');
      expect(cleanAgendaTitle('3D 프린터 구매'), '3D 프린터 구매');
    });
  });

  test('서버 시각을 기다리는 중인 updatedAt은 지금으로 본다(중단됨 깜빡임 방지)', () async {
    final db = FakeFirebaseFirestore();
    final ref = db.collection('meetings').doc('m1');
    await ref.set({
      'title': '긴 회의',
      'status': 'transcribing',
      'createdAt': DateTime(2026, 1, 1),
      'updatedAt': null,
    });
    final m = Meeting.fromFirestore(await ref.get());
    expect(m.isStalled(DateTime.now()), isFalse);
  });

  group('agendaTitleOf', () {
    test('제대로 된 제목은 그대로(번호 머리말만 뗀다)', () {
      expect(
        agendaTitleOf(AgendaItem(agenda: '안건 1: 서버 도입', order: 0)),
        '서버 도입',
      );
    });

    test('"안건 2"처럼 번호뿐이면 요약의 첫 문장으로 제목을 만든다', () {
      final item = AgendaItem(
        agenda: '안건 2',
        order: 1,
        content: '다음 방문은 12월 19일 토요일 오후 1시로 정했다. 일정 문제가 생기면 금요일로 옮긴다.',
      );
      expect(agendaTitleOf(item), '다음 방문은 12월 19일 토요일 오후 1시로 정했다');
    });

    test('요약이 길면 줄이고, 요약이 없으면 결론에서 만든다', () {
      final long = AgendaItem(agenda: '안건', order: 0, content: '가' * 60);
      expect(agendaTitleOf(long), '${'가' * 30}…');
      final fromDecision = AgendaItem(
        agenda: '3',
        order: 0,
        decision: '구직 컴퓨터를 서버로 쓴다.',
      );
      expect(agendaTitleOf(fromDecision), '구직 컴퓨터를 서버로 쓴다');
    });

    test('만들 재료가 없으면 원래 제목을 두고, 빈 제목은 채우지 않는다(기타로 간다)', () {
      expect(agendaTitleOf(AgendaItem(agenda: '안건 3', order: 2)), '안건 3');
      expect(
        agendaTitleOf(AgendaItem(agenda: ' ', order: 0, content: '공지')),
        '',
      );
    });
  });

  test('예전 회의록 본문의 할 일·한 일 줄은 읽을 때 뺀다', () async {
    final doc = await put('meetings/m/agendaItems/a', {
      'agenda': '배포',
      'order': 0,
      'content': '배포 논의\n- 할 일: 서버 점검',
      'discussions': ['금요일 배포', '한 일: 디자인 수정', '한 일주일 걸림'],
      'speakerPoints': ['할 일 - QA'],
      'decision': '금요일 배포',
    });
    final a = AgendaItem.fromFirestore(doc);
    expect(a.content, '배포 논의');
    expect(a.discussions, ['금요일 배포', '한 일주일 걸림']);
    expect(a.speakerPoints, isEmpty);
    expect(a.decision, '금요일 배포');
  });

  test('처리 시간 표시', () {
    expect(processingTimeLabel(const {}), isNull);
    expect(
      processingTimeLabel(const {
        'transcribeSec': 80,
        'chunks': 4,
        'analyzeSec': 35,
      }),
      '처리 시간: 받아쓰기 1분 20초(조각 4개) · 정리 35초',
    );
  });

  test('처리 방식 표시', () {
    expect(processingInfoLabel(const {}), isNull);
    expect(
      processingInfoLabel(const {'analyzer': 'claude-fast', 'audio': 'opus'}),
      '정리: Claude(빠른 모드) · 음성: Opus 압축',
    );
    expect(
      processingInfoLabel(const {'analyzer': 'gemini', 'audio': 'opus+wav'}),
      '정리: Gemini · 음성: Opus 압축·WAV',
    );
  });
}
