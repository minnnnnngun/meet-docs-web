import 'dart:convert';

import '../../meeting/model/meeting_model.dart';
import 'errors.dart';

export 'errors.dart';

const _unreadable = UserFacingException('AI 정리 결과를 읽지 못했습니다');

/// Gemini가 돌려준 JSON 텍스트를 안건 목록으로. 배열 순서가 order가 된다.
List<AgendaItem> parseAgenda(String raw) {
  var text = raw.trim();
  final fence = RegExp(r'^```(?:json)?\s*([\s\S]*?)\s*```$').firstMatch(text);
  if (fence != null) text = fence.group(1)!;

  final Object? decoded;
  try {
    decoded = jsonDecode(text);
  } on FormatException {
    throw _unreadable;
  }
  final list = switch (decoded) {
    List l => l,
    Map m when m['items'] is List => m['items'] as List,
    _ => throw _unreadable,
  };
  final maps = list.whereType<Map>().toList();
  if (maps.isEmpty) throw _unreadable;

  return [
    for (final (i, m) in maps.indexed)
      () {
        final moved = <String>[];
        final actions = [...strList(m['actionItems'])];
        final discussions = stripTaskLines(strList(m['discussions']), moved);
        final speakerPoints = stripTaskLines(
          strList(m['speakerPoints']),
          moved,
        );
        final content = _stripTaskText(m['content']?.toString(), moved);
        final decision = _stripTaskText(m['decision']?.toString(), moved);
        for (final t in moved) {
          if (!actions.contains(t)) actions.add(t);
        }
        return AgendaItem(
          agenda: cleanAgendaTitle(m['agenda']?.toString() ?? ''),
          order: i,
          content: content,
          discussions: discussions,
          speakerPoints: speakerPoints,
          decision: decision,
          actionItems: actions,
          actionChecked: List.filled(actions.length, false),
        );
      }(),
  ];
}

// "할 일: …", "- 한 일: …", "해야 할 일 - …" 같은 줄.
final _taskLine = RegExp(
  r'^\s*(?:[-•*·]|\d+[.)])?\s*(할\s*일|해야\s*할\s*일|앞으로\s*할\s*일|한\s*일|완료(?:한)?\s*일|진행한\s*일)\s*[:：\-–]\s*(.*)$',
);

bool _isDone(String label) => !label.contains('할');

/// 할 일·한 일 줄을 뺀다. 할 일 줄의 내용은 [moved]에 모아 할 일 목록으로 보낸다.
List<String> stripTaskLines(List<String> lines, List<String> moved) {
  final kept = <String>[];
  for (final line in lines) {
    final m = _taskLine.firstMatch(line);
    if (m == null) {
      kept.add(line);
      continue;
    }
    final body = m.group(2)!.trim();
    if (!_isDone(m.group(1)!) && body.isNotEmpty) moved.add(body);
  }
  return kept;
}

String? _stripTaskText(String? text, List<String> moved) {
  if (text == null) return null;
  final lines = stripTaskLines(text.split('\n'), moved);
  final out = lines.join('\n').trim();
  return out.isEmpty || out == 'null' ? null : out;
}
