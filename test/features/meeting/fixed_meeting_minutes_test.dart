import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_minutes_layout.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/view/fixed_meeting_minutes.dart';

void main() {
  test('빈 회의록은 지정한 머리글과 구분선만 출력한다', () {
    expect(MeetingMinutesLayout([]).toMarkdown(), '''## 회의 안건

1. 안건 1
2. 안건 2
3. 안건 3

---

## 안건 1

### 결론

---

## 안건 2

### 결론

---

## 안건 3

### 결론

---

## 기타
''');
  });

  test('앞의 안건 세 개와 나머지를 논의 순으로 유지한다', () {
    final first = AgendaItem(
      agenda: '배포',
      order: 3,
      content: '설정 확인\n## 가짜 제목',
      decision: '금요일에 배포',
      actionItems: ['점검 완료', '문서 검토'],
      actionChecked: [true],
    );
    final second = AgendaItem(agenda: '비용 #1', order: 3);
    final third = AgendaItem(agenda: '교육', order: 4);
    final extra = AgendaItem(agenda: '일정', order: 5, decision: '다음 주 재논의');
    final designatedOther = AgendaItem(agenda: ' 기타 ', order: 1, content: '공지');
    final unnamed = AgendaItem(agenda: ' ', order: 0, content: '다음 회의 질문');
    final layout = MeetingMinutesLayout([
      first,
      designatedOther,
      third,
      second,
      extra,
      unnamed,
    ]);

    expect(layout.sections.map((section) => section.items.single), [
      first,
      second,
      third,
    ]);
    expect(layout.other, [unnamed, designatedOther, extra]);

    final markdown = layout.toMarkdown();
    expect(markdown, contains('1. 배포\n2. 비용 \\#1\n3. 교육'));
    expect(markdown, contains('설정 확인 \\#\\# 가짜 제목'));
    expect(markdown, contains('- [x] 점검 완료\n- [ ] 문서 검토'));
    expect(
      RegExp(r'^### 결론$', multiLine: true).allMatches(markdown),
      hasLength(3),
    );
    expect(
      RegExp(r'^## 기타$', multiLine: true).allMatches(markdown),
      hasLength(1),
    );
    expect(markdown, contains('## 기타\n\n다음 회의 질문'));
    expect(markdown, contains('**일정**\n\n**결론**\n\n다음 주 재논의'));
  });

  test('회의에 저장한 양식의 순서와 빈 제목을 유지한다', () {
    final meeting = Meeting(
      id: '1',
      title: '사용자 양식 검증',
      status: MeetingStatus.completed,
      createdAt: DateTime.utc(2026, 11, 27, 10),
      sectionTitles: [
        '  참조  #1  ',
        'Release   notes',
        '미정',
        '  RELEASE notes  ',
        '기타',
        '회의 안건',
      ],
    ).copyWith(title: '변경한 회의 이름');
    final layout = MeetingMinutesLayout([
      AgendaItem(agenda: 'Release\tNOTES', order: 4, decision: '결론 둘'),
      AgendaItem(agenda: '참조 #1', order: 2, decision: '참조 승인'),
      AgendaItem(agenda: 'release notes', order: 1, decision: '결론 하나'),
      AgendaItem(agenda: '자유 안건', order: 3, decision: '다음에 검토'),
    ], sectionTitles: meeting.sectionTitles);

    expect(layout.toMarkdown(), r'''## 회의 안건

1. 참조 \#1
2. Release notes
3. 미정

---

## 참조 \#1

### 결론

참조 승인

---

## Release notes

### 결론

결론 하나

결론 둘

---

## 미정

### 결론

---

## 기타

**자유 안건**

**결론**

다음에 검토
''');
  });

  testWidgets('좁은 화면에서 결론 세 칸과 기존 할 일 동작을 표시한다', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final item = AgendaItem(
      id: '7',
      agenda: '배포 일정과 담당자를 확인하는 길이가 긴 안건 제목',
      order: 1,
      actionItems: ['확인하기'],
    );
    var called = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FixedMeetingMinutes(
              items: [item],
              buildActions: (row) => TextButton(
                onPressed: () => called = identical(row, item),
                child: const Text('확인하기'),
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('회의 안건'), findsOneWidget);
    expect(find.text('결론'), findsNWidgets(3));
    expect(find.text('기타'), findsOneWidget);
    await tester.tap(find.text('확인하기'));
    expect(called, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('사용자 양식의 빈 절과 맞는 안건을 화면에 표시한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: FixedMeetingMinutes(
              items: [
                AgendaItem(agenda: '주간 공유', order: 1, content: '진행 상황 공유'),
              ],
              sectionTitles: const ['다음 계획', '주간 공유'],
            ),
          ),
        ),
      ),
    );
    expect(find.text('다음 계획'), findsOneWidget);
    expect(find.text('주간 공유'), findsOneWidget);
    expect(find.text('진행 상황 공유'), findsOneWidget);
    expect(find.text('결론'), findsNWidgets(2));
    expect(find.text('안건 1'), findsNothing);
  });

  test('기본 양식에서 번호뿐인 안건 제목은 내용으로 채워 보여 준다', () {
    final md = MeetingMinutesLayout([
      AgendaItem(agenda: '서버 도입', order: 0),
      AgendaItem(agenda: '안건 2', order: 1, content: '다음 방문 일정을 정했다.'),
    ]).toMarkdown();
    expect(md, contains('2. 다음 방문 일정을 정했다'));
    expect(md, isNot(contains('2. 안건 2')));
  });

  test('맞춤 양식은 칸 이름과 정확히 같은 제목으로 칸을 찾는다', () {
    final layout = MeetingMinutesLayout(
      [AgendaItem(agenda: '안건 1', order: 0, content: '내용')],
      sectionTitles: const ['안건 1'],
    );
    expect(layout.sections.single.items, hasLength(1));
    expect(layout.other, isEmpty);
  });
}
