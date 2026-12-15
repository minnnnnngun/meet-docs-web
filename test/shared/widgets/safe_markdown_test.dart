import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/shared/widgets/safe_markdown.dart';

void main() {
  testWidgets('회의록 미리보기는 외부 그림을 불러오지 않고 대체 글만 보여 준다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Markdown(
            data: '안건\n\n![추적](https://evil.example/pixel.png)',
            sizedImageBuilder: blockedMarkdownImage,
          ),
        ),
      ),
    );
    expect(find.byType(Image), findsNothing);
    expect(find.textContaining('추적'), findsOneWidget);
  });
}
