import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/minutes_download.dart';
import 'package:meet_docs_web/features/meeting/export/minutes_exporter.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final meeting = Meeting(
    id: 'm1',
    title: '주간/회의',
    status: MeetingStatus.completed,
    createdAt: DateTime(2026, 12, 14),
    agendaItems: [AgendaItem(id: 'a', agenda: '예산', order: 0, decision: 'A안')],
  );

  test('Markdown 파일: .md 이름, 마크다운 형식, 회의록 본문', () async {
    final f = await buildMinutesFile(meeting, MinutesFormat.markdown);
    expect(f.name, '주간_회의.md');
    expect(f.mimeType, startsWith('text/markdown'));
    expect(utf8.decode(f.bytes), MinutesExporter.toMarkdown(meeting));
  });

  test('PDF 파일: .pdf 이름과 PDF 내용', () async {
    final f = await buildMinutesFile(meeting, MinutesFormat.pdf);
    expect(f.name, '주간_회의.pdf');
    expect(f.mimeType, 'application/pdf');
    expect(ascii.decode(f.bytes.sublist(0, 4)), '%PDF');
  });

  test('Word 파일: .docx 이름', () async {
    final f = await buildMinutesFile(meeting, MinutesFormat.docx);
    expect(f.name, '주간_회의.docx');
  });

  testWidgets('복사 버튼은 회의록 마크다운을 클립보드에 넣고 알려 준다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MinutesDownloadButtons(meeting: meeting)),
      ),
    );
    await tester.tap(find.text('복사'));
    await tester.pump();
    expect(copied, MinutesExporter.toMarkdown(meeting));
    expect(find.textContaining('복사했습니다'), findsOneWidget);
  });
}
