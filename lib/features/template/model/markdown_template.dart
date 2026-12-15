/// 사용자가 마크다운으로 쓴 회의록 양식에서 회의록의 칸(섹션) 제목을 뽑는다.
///
/// - `## 제목`이 칸이 된다. `##`가 하나도 없으면 `# 제목`을 칸으로 쓴다.
/// - `###` 이하는 칸 안의 세부 항목으로 보고 칸으로 만들지 않는다.
/// - 앞 번호("1.", "2)"), 끝의 `#`, 중복, 빈 제목은 정리한다.
/// - 코드 블록(```) 안의 줄은 무시한다.
library;

const maxTemplateSections = 30;
const maxSectionTitleLength = 100;
const maxTemplateMarkdownLength = 5000;

/// 새 양식을 만들 때 입력칸에 미리 채워 두는 예시.
const markdownTemplateExample = '''# 주간 회의
## 지난주 한 일
- 담당자별로 정리
## 이번 주 할 일
## 이슈와 결정 사항
## 기타''';

final _heading = RegExp(r'^\s{0,3}(#{1,6})(?:\s+|$)(.*)$');
final _closingHashes = RegExp(r'\s+#+\s*$');
final _number = RegExp(r'^\d+\s*[.)]\s*');
final _spaces = RegExp(r'\s+');

List<String> markdownSections(String markdown) {
  final byLevel = <int, List<String>>{1: [], 2: []};
  var inCode = false;
  for (final line in markdown.split('\n')) {
    if (line.trimLeft().startsWith('```')) {
      inCode = !inCode;
      continue;
    }
    if (inCode) continue;
    final m = _heading.firstMatch(line);
    if (m == null) continue;
    final level = m.group(1)!.length;
    if (level > 2) continue;
    byLevel[level]!.add(m.group(2)!);
  }
  final raw = byLevel[2]!.isNotEmpty ? byLevel[2]! : byLevel[1]!;

  final seen = <String>{};
  final out = <String>[];
  for (final r in raw) {
    var title = r
        .replaceFirst(_closingHashes, '')
        .replaceFirst(_number, '')
        .replaceAll(_spaces, ' ')
        .trim();
    if (title == '#' || title.isEmpty) continue;
    if (title.length > maxSectionTitleLength) {
      title = title.substring(0, maxSectionTitleLength);
    }
    if (!seen.add(title.toLowerCase())) continue;
    out.add(title);
    if (out.length == maxTemplateSections) break;
  }
  return out;
}
