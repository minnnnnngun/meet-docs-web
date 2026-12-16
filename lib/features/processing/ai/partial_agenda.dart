// v3 (2026-12-16): 새 파일. 아직 다 오지 않은 정리 결과(JSON 배열 앞부분)에서
//   완성된 안건 객체를 하나씩 떼어내, 처리 화면에 먼저 보여 준다.
// v5 (2026-12-16): 앞부분·뒷부분 정리 글을 이어 붙여 보여 줄 때 같은 제목 안건은 하나로 합친다.
import '../../meeting/model/meeting_model.dart';
import 'agenda_merge.dart';
import 'agenda_parser.dart';

/// 아직 다 오지 않은 정리 결과(JSON 배열 앞부분)에서 지금까지 볼 수 있는 것.
typedef PartialAgenda = ({List<AgendaItem> finished, String? drafting});

/// 완성된 안건 객체들과, 쓰고 있는 안건의 제목(알 수 있으면).
PartialAgenda readPartialAgenda(String text) {
  final objects = <String>[];
  var depth = 0;
  var inString = false;
  var escaped = false;
  var start = -1;
  for (var i = 0; i < text.length; i++) {
    final c = text[i];
    if (inString) {
      if (escaped) {
        escaped = false;
      } else if (c == r'\') {
        escaped = true;
      } else if (c == '"') {
        inString = false;
      }
      continue;
    }
    if (c == '"') {
      inString = true;
    } else if (c == '{') {
      if (depth == 0) start = i;
      depth++;
    } else if (c == '}' && depth > 0) {
      depth--;
      if (depth == 0 && start >= 0) {
        objects.add(text.substring(start, i + 1));
        start = -1;
      }
    }
  }

  var finished = const <AgendaItem>[];
  if (objects.isNotEmpty) {
    try {
      finished = combineSameTitles(parseAgenda('[${objects.join(',')}]'));
    } catch (_) {}
  }
  String? drafting;
  if (depth > 0 && start >= 0) {
    final m = RegExp(
      r'"agenda"\s*:\s*"((?:[^"\\]|\\.)*)"',
    ).firstMatch(text.substring(start));
    if (m != null) drafting = cleanAgendaTitle(m.group(1)!);
  }
  return (finished: finished, drafting: drafting);
}
