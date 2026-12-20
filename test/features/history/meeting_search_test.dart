// v10 (2026-12-21): 안건·결론 검색과 찾은 곳 표시 테스트를 더했다.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/features/history/view/history_screen.dart';
import 'package:meet_docs_web/features/history/meeting_search.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/meeting/provider/meeting_provider.dart';

Meeting _m(String id, String title, {String? raw, String? people}) => Meeting(
  id: id,
  title: title,
  status: MeetingStatus.completed,
  createdAt: DateTime(2026, 12, 14),
  rawText: raw,
  participants: people,
);

final _all = [
  _m('1', '주간 회의', raw: '서버 컴퓨터 도입을 논의', people: '홍길동, 김철수'),
  _m('2', '기관 방문', raw: '다음 방문 일정은 금요일'),
  _m('3', 'Design Review'),
];

void main() {
  group('filterMeetings', () {
    test('빈 검색어면 전부', () {
      expect(filterMeetings(_all, '  '), _all);
    });

    test('제목·참석자·원문에서 찾는다', () {
      expect(filterMeetings(_all, '방문').map((m) => m.id), ['2']);
      expect(filterMeetings(_all, '김철수').map((m) => m.id), ['1']);
      expect(filterMeetings(_all, '서버').map((m) => m.id), ['1']);
    });

    test('정리된 안건(제목·요약·논의·결론)에서도 찾고, 찾은 곳을 알려 준다', () {
      final m = Meeting(
        id: '4',
        title: '정기 회의',
        status: MeetingStatus.completed,
        createdAt: DateTime(2026, 12, 14),
        agendaItems: [
          AgendaItem(
            agenda: '서버 이전',
            order: 0,
            content: '다음 주 화요일에 클라우드로 옮긴다',
            decision: '예산 200만 원 승인',
          ),
        ],
      );
      expect(filterMeetings([..._all, m], '예산 승인').map((m) => m.id), ['4']);
      final hit = meetingMatch(m, '클라우드')!;
      expect(hit.where, '안건 · 서버 이전');
      expect(hit.text, contains('클라우드'));
      // 제목에서 다 찾았으면 따로 보여 주지 않는다.
      expect(meetingMatch(m, '정기'), isNull);
      expect(meetingMatch(_all[0], '서버')!.where, '원문');
    });

    test('영문은 대소문자를 가리지 않고, 여러 단어는 모두 들어 있어야 한다', () {
      expect(filterMeetings(_all, 'design').map((m) => m.id), ['3']);
      expect(filterMeetings(_all, '방문 금요일').map((m) => m.id), ['2']);
      expect(filterMeetings(_all, '방문 서버'), isEmpty);
    });
  });

  testWidgets('검색창에 입력하면 목록이 좁혀지고, 없으면 안내한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          meetingsWithAgendaProvider.overrideWith((ref) => Stream.value(_all)),
        ],
        child: MaterialApp(
          theme: workspaceTheme(),
          home: const HistoryScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('주간 회의'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '방문');
    await tester.pump();
    expect(find.text('주간 회의'), findsNothing);
    expect(find.text('기관 방문'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '없는말');
    await tester.pump();
    expect(find.textContaining('검색 결과가 없습니다'), findsOneWidget);
  });
}
