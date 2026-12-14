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
        final actions = strList(m['actionItems']);
        return AgendaItem(
          agenda: cleanAgendaTitle(m['agenda']?.toString() ?? ''),
          order: i,
          content: m['content']?.toString(),
          discussions: strList(m['discussions']),
          speakerPoints: strList(m['speakerPoints']),
          decision: m['decision']?.toString(),
          completedItems: strList(m['completedItems']),
          actionItems: actions,
          actionChecked: List.filled(actions.length, false),
        );
      }(),
  ];
}
