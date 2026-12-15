import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/template/model/markdown_template.dart';

void main() {
  test('## 제목이 회의록의 칸이 된다', () {
    const md = '''
# 주간 회의
## 지난주 한 일
- 담당자별로
## 이번 주 할 일
### 세부
## 이슈
''';
    expect(markdownSections(md), ['지난주 한 일', '이번 주 할 일', '이슈']);
  });

  test('## 가 없으면 # 제목을 칸으로 쓴다', () {
    expect(markdownSections('# 개요\n내용\n# 결정 사항'), ['개요', '결정 사항']);
  });

  test('번호, 끝의 #, 중복, 빈 제목은 정리한다', () {
    const md = '## 1. 개요 ##\n## 2) 결정\n##   \n## 개요\n##결정 사항';
    expect(markdownSections(md), ['개요', '결정']);
  });

  test('코드 블록 안의 # 은 무시하고, 칸은 30개까지', () {
    final many = List.generate(40, (i) => '## 칸$i').join('\n');
    expect(markdownSections(many), hasLength(30));
    expect(markdownSections('```\n## 아님\n```\n## 맞음'), ['맞음']);
  });

  test('너무 긴 제목은 100자로 자른다', () {
    expect(markdownSections('## ${'가' * 150}').single.length, 100);
  });
}
