import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/shared/widgets/status_badge.dart';

Future<void> _pumpBadge(WidgetTester tester, String label) => tester.pumpWidget(
  MaterialApp(home: Scaffold(body: StatusBadge(statusLabel: label))),
);

void main() {
  const cases = {
    'completed': '완료',
    'processing': '변환 중',
    'failed': '실패',
    'pending': '미완료',
  };

  for (final entry in cases.entries) {
    testWidgets('${entry.key} 상태는 "${entry.value}"로 보인다', (tester) async {
      await _pumpBadge(tester, entry.key);
      expect(find.text(entry.value), findsOneWidget);
    });
  }

  testWidgets('모르는 상태는 미완료로 보인다', (tester) async {
    await _pumpBadge(tester, 'something-new');
    expect(find.text('미완료'), findsOneWidget);
  });
}
