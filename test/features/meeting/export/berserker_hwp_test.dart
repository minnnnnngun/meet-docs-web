// v6 (2026-12-16): 버서커 양식 회의의 HWP 제목 고정 테스트.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/berserker_hwp.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_minutes_layout.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/prompts.dart';
import 'package:meet_docs_web/features/template/model/hwp_form.dart';
import 'package:meet_docs_web/features/template/model/template_model.dart';

void main() {
  Meeting meeting(List<AgendaItem> items) => Meeting(
    id: 'm',
    title: '주간 회의',
    status: MeetingStatus.completed,
    createdAt: DateTime(2026, 12, 15, 19, 5),
    participants: '홍길동, 김철수',
    agendaItems: items,
  );

  test('안건·알림을 각 칸으로 나누고, 시설 협의 칸엔 안건 정리 문장을 넣는다', () {
    final f = berserkerHwpFields(
      meeting([
        AgendaItem(
          agenda: '배포 일정',
          order: 0,
          content: '금요일 배포를 논의했다.',
          discussions: ['테스트 먼저'],
          decision: '금요일 배포',
          actionItems: ['QA 요청', '공지 작성'],
          actionChecked: [true],
        ),
        AgendaItem(agenda: '디자인 개선', order: 1, content: '색 통일'),
        AgendaItem(agenda: '서버 도입', order: 2, decision: '다음 달 구매'),
        AgendaItem(agenda: '네 번째 안건', order: 3, content: '요약 제외'),
        AgendaItem(agenda: '기타 / 알림', order: 4, content: '다음 회의 12/22'),
      ]),
    );
    expect(f['일시'], '2026. 12. 15.(화)');
    expect(f['참석자'], '홍길동, 김철수');
    expect(f['안건'], '1. 배포 일정\n2. 디자인 개선\n3. 서버 도입\n4. 네 번째 안건');
    expect(
      f['회의 내용'],
      '가. 배포 일정\n금요일 배포를 논의했다.\n- 테스트 먼저\n→ 결론: 금요일 배포\n\n'
      '나. 디자인 개선\n색 통일\n\n다. 서버 도입\n→ 결론: 다음 달 구매\n\n'
      '라. 네 번째 안건\n요약 제외',
    );
    // 한 일·할 일은 적지 않는다.
    expect(f.values.join(), isNot(contains('할 일')));
    expect(
      f['시설과의 협의사항'],
      '1. 배포 일정: 금요일 배포를 논의했다.\n2. 디자인 개선: 색 통일\n'
      '3. 서버 도입: 다음 달 구매',
    );
    expect(f['기타 / 알림'], '다음 회의 12/22');
  });

  test('버서커 표시는 정리 지시에만 쓰이고 회의록 칸이 되지 않는다', () {
    final prompt = analyzePrompt('원문', const [berserkerFormMarker]);
    expect(prompt, contains('기본 회의록 양식'));
    expect(prompt, contains(berserkerNoticeTitle));
    expect(prompt, isNot(contains(berserkerFormMarker)));
    expect(
      analyzePrompt('원문', const []),
      isNot(contains(berserkerNoticeTitle)),
    );

    final layout = MeetingMinutesLayout(
      const [],
      sectionTitles: const [berserkerFormMarker],
    );
    expect(layout.sections.map((s) => s.heading), ['안건 1', '안건 2', '안건 3']);
  });

  test('사용자 양식은 칸마다 고른 내용으로 채우고, 비워 두기 칸은 넣지 않는다', () {
    final m = meeting([
      AgendaItem(
        agenda: '배포',
        order: 0,
        decision: '금요일',
        completedItems: ['서버 세팅'],
      ),
    ]);
    expect(
      hwpFieldsFor(m, const {
        '회의명': HwpFieldKind.title,
        '결정 사항': HwpFieldKind.decisions,
        '장소': HwpFieldKind.none,
      }),
      {'회의명': '주간 회의', '결정 사항': '1. 배포: 금요일'},
    );
  });

  test('HWP 맨 위 제목 칸에는 회의 제목, 비었으면 양식 글을 그대로', () {
    expect(hwpTitle(meeting(const [])), '주간 회의');
    final blank = Meeting(
      id: 'x',
      title: '  ',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026),
    );
    expect(hwpTitle(blank), isNull);
  });

  test('버서커 회의록 양식으로 만든 회의는 HWP 제목을 양식 글 그대로 둔다', () {
    final m = Meeting(
      id: 'x',
      title: '12월 3주차 정기회의',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026),
      sectionTitles: const [berserkerFormMarker],
    );
    expect(hwpTitle(m), isNull);
  });

  test('회의 내용 번호는 가, 나, 다 … 하 다음은 가1', () {
    expect([for (var i = 0; i < 3; i++) hangulMark(i)], ['가', '나', '다']);
    expect(hangulMark(13), '하');
    expect(hangulMark(14), '가1');
  });

  test('장소·진행자·기록자는 회의에 저장한 값으로 채운다', () {
    final m = Meeting(
      id: 'm',
      title: 't',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026),
      place: '3층 회의실',
      host: '홍길동',
      recorder: '김철수',
    );
    final f = berserkerHwpFields(m);
    expect(f['장소'], '3층 회의실');
    expect(f['진행자'], '홍길동');
    expect(f['기록자'], '김철수');
  });

  test('HWP 회의 내용에는 말한 사람 표시(참석자·회의 진행자 등)를 적지 않는다', () {
    expect(stripSpeakerLabel('회의 진행자: 토요일에 보여 드려야 함'), '토요일에 보여 드려야 함');
    expect(stripSpeakerLabel('참석자: 백엔드가 먼저 끝나야 함'), '백엔드가 먼저 끝나야 함');
    expect(stripSpeakerLabel('관장님(진행자 전달): 서버비 이야기는 그만'), '서버비 이야기는 그만');
    expect(stripSpeakerLabel('화자 1：좋아요'), '좋아요');
    expect(stripSpeakerLabel('금요일 오후 11:59까지 완료'), '금요일 오후 11:59까지 완료');
    expect(stripSpeakerLabel('라벨 없는 발언'), '라벨 없는 발언');

    final m = Meeting(
      id: 'm',
      title: 't',
      status: MeetingStatus.completed,
      createdAt: DateTime(2026, 12, 15),
      agendaItems: [
        AgendaItem(
          agenda: '일정',
          order: 0,
          speakerPoints: const ['회의 진행자: QA를 미리 해야 함', '참석자: 목요일까지 끝냄'],
        ),
      ],
    );
    final content = berserkerHwpFields(m)['회의 내용']!;
    expect(content, contains('- QA를 미리 해야 함'));
    expect(content, contains('- 목요일까지 끝냄'));
    expect(content, isNot(contains('진행자')));
    expect(content, isNot(contains('참석자')));
  });
}
