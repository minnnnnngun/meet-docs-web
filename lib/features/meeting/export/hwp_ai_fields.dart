// v11 (2026-12-21): 새 파일. "AI가 칸 이름에 맞게 작성" 칸을 정리된 회의록으로 채운다.
//   쓴 글은 회의의 hwpExtra(사용자가 적은 칸 글)에 넣어, 받을 때 확인·수정하고 다음에 다시 쓴다.
import 'dart:convert';

import '../../processing/ai/json_writer.dart';
import '../../template/model/hwp_form.dart';
import '../model/meeting_model.dart';

/// AI가 채울 칸 중 아직 글이 없는 칸 이름.
List<String> aiFieldsToWrite(Meeting m, Map<String, HwpFieldKind> kinds) => [
  for (final e in kinds.entries)
    if (e.value == HwpFieldKind.ai && (m.hwpExtra[e.key] ?? '').trim().isEmpty)
      e.key,
];

/// 칸마다 넣을 글을 쓰게 하는 지시.
String hwpFieldPrompt(Meeting m, List<String> labels) {
  final buf = StringBuffer()
    ..writeln('아래 회의록을 보고 한글 회의록 양식의 각 칸에 들어갈 글을 써서 JSON 배열로만 답하세요.')
    ..writeln('형식: [{"label": "칸 이름", "text": "칸에 넣을 글"}]')
    ..writeln('- label은 아래 칸 이름을 그대로 쓰고, 칸마다 하나씩 답하세요.')
    ..writeln('- 칸 이름의 뜻에 맞는 내용만 회의록에서 골라 짧게 쓰세요.')
    ..writeln('- 여러 가지면 줄을 바꿔 "- "로 시작하세요. 한 칸은 5줄 이내로 쓰세요.')
    ..writeln('- 회의록에 맞는 내용이 없으면 text를 ""로 두세요. 지어내지 마세요.')
    ..writeln()
    ..writeln('칸 이름:');
  for (final (i, l) in labels.indexed) {
    buf.writeln('${i + 1}. $l');
  }
  buf
    ..writeln()
    ..writeln('회의 제목: ${m.title}')
    ..writeln('날짜: ${m.formattedDate}');
  if ((m.participants ?? '').trim().isNotEmpty) {
    buf.writeln('참석자: ${m.participants}');
  }
  buf
    ..writeln()
    ..writeln('회의록:');
  for (final it in m.agendaItems) {
    buf
      ..writeln()
      ..writeln('## ${it.agenda}');
    if ((it.content ?? '').trim().isNotEmpty) buf.writeln(it.content!.trim());
    for (final d in it.discussions) {
      if (d.trim().isNotEmpty) buf.writeln('- ${d.trim()}');
    }
    if ((it.decision ?? '').trim().isNotEmpty) {
      buf.writeln('결론 — ${it.decision!.trim()}');
    }
    final todos = it.actionItems.where((a) => a.trim().isNotEmpty);
    if (todos.isNotEmpty) buf.writeln('정한 일 — ${todos.join(', ')}');
  }
  return buf.toString().trim();
}

/// AI 답에서 칸 이름 → 글. 띄어쓰기가 달라도 [labels]의 이름으로 맞춘다.
Map<String, String> parseHwpFieldTexts(String json, List<String> labels) {
  var text = json.trim();
  final start = text.indexOf('[');
  final end = text.lastIndexOf(']');
  if (start < 0 || end <= start) return const {};
  text = text.substring(start, end + 1);
  final Object? data;
  try {
    data = jsonDecode(text);
  } catch (_) {
    return const {};
  }
  if (data is! List) return const {};
  String norm(String s) => s.replaceAll(RegExp(r'\s+'), '');
  final byNorm = {for (final l in labels) norm(l): l};
  return {
    for (final row in data)
      if (row is Map &&
          row['label'] is String &&
          row['text'] is String &&
          byNorm.containsKey(norm(row['label'] as String)) &&
          (row['text'] as String).trim().isNotEmpty)
        byNorm[norm(row['label'] as String)]!: (row['text'] as String).trim(),
  };
}

/// AI 칸 글을 써서 [Meeting.hwpExtra]에 넣은 회의. 쓸 칸이 없거나 실패하면 그대로.
Future<Meeting> withAiHwpFields(
  Meeting m,
  Map<String, HwpFieldKind> kinds,
  JsonWriter writer,
) async {
  final labels = aiFieldsToWrite(m, kinds);
  if (labels.isEmpty || m.agendaItems.isEmpty) return m;
  final texts = parseHwpFieldTexts(
    await writer.writeJson(hwpFieldPrompt(m, labels)),
    labels,
  );
  if (texts.isEmpty) return m;
  return m.copyWith(hwpExtra: {...m.hwpExtra, ...texts});
}
