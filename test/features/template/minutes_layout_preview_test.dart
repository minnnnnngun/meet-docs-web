import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/template/view/minutes_layout_preview.dart';

void main() {
  testWidgets('기본 양식을 마크다운 기호 없이 제목·목록으로 보여 준다', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(child: MinutesLayoutPreview()),
        ),
      ),
    );
    expect(find.text('회의 안건'), findsOneWidget);
    expect(find.text('안건 1'), findsWidgets);
    expect(find.text('결론'), findsNWidgets(3));
    expect(find.text('기타'), findsOneWidget);
    expect(find.textContaining('##'), findsNothing);
    expect(find.textContaining('---'), findsNothing);
  });
}
