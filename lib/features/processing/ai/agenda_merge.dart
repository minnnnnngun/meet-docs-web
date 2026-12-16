// v5 (2026-12-16): 새 파일. 긴 회의를 앞부분·뒷부분으로 나눠 정리한 결과를 하나로 합친다.
//   같은 제목은 한 안건으로 합치고, 양식 순서(템플릿 제목) 또는 중요도 순으로 다시 세운다.
import '../../meeting/model/meeting_model.dart';
import '../../template/model/template_model.dart';
import 'prompts.dart' show analysisTitles, maxDiscussions;

/// 같은 주제인지 비교할 때 쓰는 제목(띄어쓰기·대소문자 무시).
String _key(String title) => title.replaceAll(RegExp(r'\s+'), '').toLowerCase();

/// 같은 제목 안건을 앞에 나온 자리로 합친다(순서는 처음 나온 순서).
List<AgendaItem> combineSameTitles(List<AgendaItem> items) {
  final byKey = <String, int>{};
  final out = <AgendaItem>[];
  for (final item in items) {
    final k = _key(item.agenda);
    final at = byKey[k];
    if (k.isEmpty || at == null) {
      if (k.isNotEmpty) byKey[k] = out.length;
      out.add(item);
    } else {
      out[at] = _merge(out[at], item);
    }
  }
  return out;
}

/// 앞부분 [first]와 뒷부분 [second] 정리 결과를 합친 회의록.
/// 템플릿 제목이 있으면 그 순서대로, 기본 양식이면 많이 논의된 안건부터 세운다
/// (기본 양식은 앞 3개가 안건 1~3, 나머지는 "기타"가 된다).
List<AgendaItem> mergeAgendaParts(
  List<AgendaItem> first,
  List<AgendaItem> second,
  List<String> sectionTitles,
) {
  final merged = combineSameTitles([...first, ...second]);
  final titles = analysisTitles(sectionTitles).map(_key).toList();
  final List<AgendaItem> ordered;
  if (titles.isNotEmpty) {
    int rank(AgendaItem i) {
      final at = titles.indexOf(_key(i.agenda));
      return at < 0 ? titles.length : at;
    }

    ordered = _stableSort(merged, (a, b) => rank(a).compareTo(rank(b)));
  } else {
    final notice = _key(berserkerNoticeTitle);
    int tail(AgendaItem i) => _key(i.agenda) == notice ? 1 : 0;
    ordered = _stableSort(merged, (a, b) {
      final t = tail(a).compareTo(tail(b));
      return t != 0 ? t : _weight(b).compareTo(_weight(a));
    });
  }
  return [for (final (i, item) in ordered.indexed) _copy(item, order: i)];
}

/// 많이 논의된 정도(논의 내용·결론·할 일 수).
int _weight(AgendaItem i) =>
    i.discussions.length +
    (i.decision?.trim().isNotEmpty == true ? 2 : 0) +
    i.actionItems.length +
    (i.content?.trim().isNotEmpty == true ? 1 : 0);

List<T> _stableSort<T>(List<T> list, int Function(T, T) compare) {
  final indexed = list.indexed.toList()
    ..sort((a, b) {
      final c = compare(a.$2, b.$2);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  return [for (final e in indexed) e.$2];
}

String? _join(String? a, String? b) {
  final x = a?.trim() ?? '';
  final y = b?.trim() ?? '';
  if (x.isEmpty) return y.isEmpty ? null : y;
  if (y.isEmpty || x == y) return x;
  return '$x $y';
}

/// 앞 안건 [a]에 이어지는 [b]를 합친다. 논의 내용은 상한 안에서 뒷부분 몫을 2개까지 남긴다.
AgendaItem _merge(AgendaItem a, AgendaItem b) {
  final later = b.discussions.where((d) => !a.discussions.contains(d)).toList();
  final keepLater = later.length < 2 ? later.length : 2;
  final discussions = [
    ...a.discussions.take(maxDiscussions - keepLater),
    ...later,
  ].take(maxDiscussions).toList();
  final actions = [
    ...a.actionItems,
    for (final t in b.actionItems)
      if (!a.actionItems.contains(t)) t,
  ];
  return AgendaItem(
    agenda: a.agenda,
    order: a.order,
    content: _join(a.content, b.content),
    discussions: discussions,
    decision: _join(a.decision, b.decision),
    actionItems: actions,
    actionChecked: List.filled(actions.length, false),
  );
}

AgendaItem _copy(AgendaItem i, {required int order}) => AgendaItem(
  agenda: i.agenda,
  order: order,
  content: i.content,
  discussions: i.discussions,
  decision: i.decision,
  actionItems: i.actionItems,
  actionChecked: List.filled(i.actionItems.length, false),
);
