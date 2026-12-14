import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../model/meeting_minutes_layout.dart';
import '../model/meeting_model.dart';

enum _Kind { heading, subheading, label, bullet, paragraph, divider }

typedef _Block = ({_Kind kind, String text});

/// 회의록을 Markdown·PDF·DOCX로 만든다(브라우저에서 생성).
/// PDF·DOCX는 회의록 양식 마크다운을 블록으로 읽어 같은 구성으로 그린다.
abstract final class MinutesExporter {
  static String toMarkdown(Meeting m) => MeetingMinutesLayout(
    m.agendaItems,
    sectionTitles: m.sectionTitles,
  ).toMarkdown();

  static String fileName(Meeting m, String ext) {
    final base = m.title.trim().isEmpty ? '회의록' : m.title.trim();
    return '${base.replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.$ext';
  }

  static Future<Uint8List> toPdf(Meeting m) async {
    final font = pw.Font.ttf(await rootBundle.load('fonts/NanumGothic.ttf'));
    final theme = pw.ThemeData.withFont(base: font, bold: font);
    final doc = pw.Document(theme: theme, title: m.title);
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (_) => [
          pw.Text(m.title, style: const pw.TextStyle(fontSize: 20)),
          pw.SizedBox(height: 4),
          pw.Text(
            m.formattedDate,
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 16),
          for (final b in _blocks(toMarkdown(m))) _pdfBlock(b),
        ],
      ),
    );
    return doc.save();
  }

  static pw.Widget _pdfBlock(_Block b) => switch (b.kind) {
    _Kind.heading => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 10, bottom: 6),
      child: pw.Text(b.text, style: const pw.TextStyle(fontSize: 15)),
    ),
    _Kind.subheading => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 6, bottom: 4),
      child: pw.Text(b.text, style: const pw.TextStyle(fontSize: 12.5)),
    ),
    _Kind.label => pw.Padding(
      padding: const pw.EdgeInsets.only(top: 4, bottom: 2),
      child: pw.Text(
        b.text,
        style: const pw.TextStyle(fontSize: 10.5, color: PdfColors.grey800),
      ),
    ),
    _Kind.bullet => pw.Padding(
      padding: const pw.EdgeInsets.only(left: 10, bottom: 2),
      child: pw.Text('• ${b.text}', style: const pw.TextStyle(fontSize: 10.5)),
    ),
    _Kind.paragraph => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Text(b.text, style: const pw.TextStyle(fontSize: 10.5)),
    ),
    _Kind.divider => pw.Divider(color: PdfColors.grey400, thickness: 0.5),
  };

  static Uint8List toDocx(Meeting m) {
    final body = StringBuffer()
      ..write(_para(m.title, style: 'Title'))
      ..write(_para(m.formattedDate));
    for (final b in _blocks(toMarkdown(m))) {
      body.write(switch (b.kind) {
        _Kind.heading => _para(b.text, style: 'Heading1'),
        _Kind.subheading => _para(b.text, style: 'Heading2'),
        _Kind.label => _para(b.text, bold: true),
        _Kind.bullet => _para('• ${b.text}', indent: true),
        _Kind.paragraph => _para(b.text),
        _Kind.divider => _para(''),
      });
    }
    final document =
        '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
        '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
        '<w:body>$body<w:sectPr/></w:body></w:document>';

    final archive = Archive()
      ..addFile(ArchiveFile.string('[Content_Types].xml', _contentTypes))
      ..addFile(ArchiveFile.string('_rels/.rels', _rels))
      ..addFile(ArchiveFile.string('word/document.xml', document))
      ..addFile(ArchiveFile.string('word/styles.xml', _styles))
      ..addFile(
        ArchiveFile.string('word/_rels/document.xml.rels', _documentRels),
      );
    return ZipEncoder().encodeBytes(archive);
  }

  static String _para(
    String text, {
    String? style,
    bool bold = false,
    bool indent = false,
  }) {
    final pPr = [
      if (style != null) '<w:pStyle w:val="$style"/>',
      if (indent) '<w:ind w:left="360"/>',
    ].join();
    final rPr = bold ? '<w:rPr><w:b/></w:rPr>' : '';
    return '<w:p>${pPr.isEmpty ? '' : '<w:pPr>$pPr</w:pPr>'}'
        '<w:r>$rPr<w:t xml:space="preserve">${_xml(text)}</w:t></w:r></w:p>';
  }

  static String _xml(String s) => const HtmlEscape(
    HtmlEscapeMode(escapeLtGt: true, escapeQuot: true, escapeApos: false),
  ).convert(s);

  /// 회의록 양식 마크다운(MeetingMinutesLayout.toMarkdown)을 블록으로.
  static List<_Block> _blocks(String markdown) {
    final out = <_Block>[];
    for (final raw in markdown.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) continue;
      if (line == '---') {
        out.add((kind: _Kind.divider, text: ''));
      } else if (line.startsWith('### ')) {
        out.add((kind: _Kind.subheading, text: _plain(line.substring(4))));
      } else if (line.startsWith('## ')) {
        out.add((kind: _Kind.heading, text: _plain(line.substring(3))));
      } else if (line.startsWith('**') && line.endsWith('**')) {
        out.add((
          kind: _Kind.label,
          text: _plain(line.substring(2, line.length - 2)),
        ));
      } else if (line.startsWith('- ')) {
        var item = line.substring(2);
        if (item.startsWith('[x] ')) item = '☑ ${item.substring(4)}';
        if (item.startsWith('[ ] ')) item = '☐ ${item.substring(4)}';
        out.add((kind: _Kind.bullet, text: _plain(item)));
      } else {
        out.add((kind: _Kind.paragraph, text: _plain(line)));
      }
    }
    return out;
  }

  /// 마크다운 이스케이프(\#, \* 등)를 풀어 보이는 글자로.
  static String _plain(String s) =>
      s.replaceAllMapped(RegExp(r'\\(.)'), (m) => m[1]!);

  static const _contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '<Override PartName="/word/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>'
      '</Types>';

  static const _rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';

  static const _documentRels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';

  static const _styles =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:docDefaults><w:rPrDefault><w:rPr><w:rFonts w:ascii="Malgun Gothic" w:hAnsi="Malgun Gothic" w:eastAsia="Malgun Gothic"/><w:sz w:val="21"/></w:rPr></w:rPrDefault></w:docDefaults>'
      '<w:style w:type="paragraph" w:styleId="Title"><w:name w:val="Title"/><w:rPr><w:b/><w:sz w:val="36"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading1"><w:name w:val="heading 1"/><w:pPr><w:spacing w:before="240" w:after="80"/></w:pPr><w:rPr><w:b/><w:sz w:val="30"/></w:rPr></w:style>'
      '<w:style w:type="paragraph" w:styleId="Heading2"><w:name w:val="heading 2"/><w:pPr><w:spacing w:before="160" w:after="60"/></w:pPr><w:rPr><w:b/><w:sz w:val="25"/></w:rPr></w:style>'
      '</w:styles>';
}
