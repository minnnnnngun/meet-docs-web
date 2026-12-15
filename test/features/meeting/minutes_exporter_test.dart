import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/export/minutes_exporter.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_minutes_layout.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final meeting = Meeting(
    id: 'm1',
    title: 'R&D <주간> 회의',
    status: MeetingStatus.completed,
    createdAt: DateTime(2026, 12, 13, 10),
    agendaItems: [
      AgendaItem(
        id: 'a',
        agenda: '예산',
        order: 0,
        decision: 'A안 채택',
        actionItems: ['견적 받기'],
      ),
      AgendaItem(id: 'b', agenda: '일정', order: 1, decision: '다음 주 재논의'),
    ],
  );

  test('toMarkdown은 회의록 양식 마크다운과 같다', () {
    expect(
      MinutesExporter.toMarkdown(meeting),
      MeetingMinutesLayout(
        meeting.agendaItems,
        sectionTitles: meeting.sectionTitles,
      ).toMarkdown(),
    );
  });

  test('toPdf는 PDF 파일을 만든다', () async {
    final bytes = await MinutesExporter.toPdf(meeting);
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('toDocx의 본문에 제목·안건이 들어 있고(할 일은 빼고) 특수문자를 이스케이프한다', () {
    final zip = ZipDecoder().decodeBytes(MinutesExporter.toDocx(meeting));
    for (final name in [
      '[Content_Types].xml',
      '_rels/.rels',
      'word/document.xml',
    ]) {
      expect(zip.findFile(name), isNotNull, reason: name);
    }
    final xml = utf8.decode(zip.findFile('word/document.xml')!.content);
    expect(xml, contains('R&amp;D &lt;주간&gt; 회의'));
    expect(xml, contains('예산'));
    expect(xml, contains('A안 채택'));
    expect(xml, isNot(contains('견적 받기')));
    expect(xml, isNot(contains('R&D')));
  });

  test('fileName은 파일명에 쓸 수 없는 문자를 바꾼다', () {
    final m = meeting.copyWith(title: 'a/b:c*d?');
    expect(MinutesExporter.fileName(m, 'pdf'), 'a_b_c_d_.pdf');
  });

  test('이미 저장된 안건 제목의 번호 머리말도 회의록에서 뗀다', () {
    final m = meeting.copyWith(
      agendaItems: [AgendaItem(id: 'x', agenda: '안건 1: 서버 도입', order: 0)],
    );
    final md = MinutesExporter.toMarkdown(m);
    expect(md, contains('1. 서버 도입'));
    expect(md, isNot(contains('안건 1: 서버 도입')));
  });
}
