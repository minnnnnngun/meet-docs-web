/// 회의록 본문에 섞인 할 일·한 일 줄을 걸러낸다.
/// AI 정리 결과와, 이미 저장된 예전 회의록을 읽을 때 모두 쓴다.
library;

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

String? stripTaskText(String? text, List<String> moved) {
  if (text == null) return null;
  final lines = stripTaskLines(text.split('\n'), moved);
  final out = lines.join('\n').trim();
  return out.isEmpty || out == 'null' ? null : out;
}
