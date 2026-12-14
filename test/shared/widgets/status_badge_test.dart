import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/shared/widgets/status_badge.dart';

Future<void> _pump(
  WidgetTester tester,
  MeetingStatus s, {
  bool stalled = false,
}) => tester.pumpWidget(
  MaterialApp(
    home: Scaffold(
      body: StatusBadge(status: s, stalled: stalled),
    ),
  ),
);

void main() {
  const cases = {
    MeetingStatus.transcribing: '변환 중',
    MeetingStatus.analyzing: '정리 중',
    MeetingStatus.completed: '완료',
    MeetingStatus.failed: '실패',
  };

  for (final entry in cases.entries) {
    testWidgets('${entry.key.name} 상태는 "${entry.value}"로 보인다', (tester) async {
      await _pump(tester, entry.key);
      expect(find.text(entry.value), findsOneWidget);
    });
  }

  testWidgets('처리가 중단된 회의는 "중단됨"으로 보인다', (tester) async {
    await _pump(tester, MeetingStatus.transcribing, stalled: true);
    expect(find.text('중단됨'), findsOneWidget);
  });
}
