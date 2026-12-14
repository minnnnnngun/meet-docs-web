import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/theme/workspace_theme.dart';
import 'package:meet_docs_web/shared/widgets/app_modal.dart';
import 'package:meet_docs_web/shared/widgets/status_badge.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

Future<void> _show(WidgetTester tester, {required bool dark}) async {
  await tester.pumpWidget(
    MaterialApp(
      key: ValueKey(dark),
      theme: workspaceTheme(dark: dark),
      home: const Scaffold(
        body: AppModal(title: '제목', icon: Icons.info_outline),
      ),
    ),
  );
}

Color _iconColor(WidgetTester tester) =>
    tester.widget<Icon>(find.byIcon(Icons.info_outline)).color!;

void main() {
  tearDown(() => workspaceTheme(dark: false));

  testWidgets('라이트로 한 번 그린 뒤 다크로 바꾸면 모달도 다크 색을 쓴다', (tester) async {
    await _show(tester, dark: false);
    final light = _iconColor(tester);
    await _show(tester, dark: true);
    expect(_iconColor(tester), isNot(light));
    expect(_iconColor(tester), WorkspaceColors.primary);
  });

  testWidgets('다크에서 실패 배지 배경은 어두운 색이다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: workspaceTheme(dark: true),
        home: const Scaffold(
          body: StatusBadge(status: MeetingStatus.failed),
        ),
      ),
    );
    final box = tester.widget<Container>(
      find.ancestor(of: find.text('실패'), matching: find.byType(Container)),
    );
    final bg = (box.decoration! as BoxDecoration).color!;
    expect(bg.computeLuminance(), lessThan(0.2));
  });
}
