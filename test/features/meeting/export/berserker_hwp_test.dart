import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/berserker_hwp.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_minutes_layout.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/prompts.dart';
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

  test('안건·시설 협의·알림을 각 칸으로 나눈다', () {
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
        AgendaItem(agenda: '시설과의 협의사항', order: 2, content: '3층 회의실 대여'),
        AgendaItem(agenda: '기타 / 알림', order: 3, content: '다음 회의 12/22'),
      ]),
    );
    expect(f['일시'], '2026년 12월 15일 (화) 19:05');
    expect(f['참석자'], '홍길동, 김철수');
    expect(f['안건'], '1. 배포 일정\n2. 디자인 개선');
    expect(
      f['회의내용'],
      '1. 배포 일정\n금요일 배포를 논의했다.\n- 테스트 먼저\n→ 결론: 금요일 배포\n'
      '- [완료] 할 일: QA 요청\n- 할 일: 공지 작성\n\n2. 디자인 개선\n색 통일',
    );
    expect(f['시설과의협의사항'], '3층 회의실 대여');
    expect(f['기타/알림'], '다음 회의 12/22');
  });

  test('버서커 표시는 정리 지시에만 쓰이고 회의록 칸이 되지 않는다', () {
    final prompt = analyzePrompt('원문', const [berserkerFormMarker]);
    expect(prompt, contains('기본 회의록 양식'));
    expect(prompt, contains(berserkerFacilityTitle));
    expect(prompt, isNot(contains(berserkerFormMarker)));
    expect(analyzePrompt('원문', const []), isNot(contains(berserkerFacilityTitle)));

    final layout = MeetingMinutesLayout(
      const [],
      sectionTitles: const [berserkerFormMarker],
    );
    expect(layout.sections.map((s) => s.heading), ['안건 1', '안건 2', '안건 3']);
  });
}
