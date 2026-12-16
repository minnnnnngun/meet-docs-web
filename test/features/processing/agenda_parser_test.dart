// v3 (2026-12-16): 본문 할 일·한 일 거르기와 목록 개수 상한 테스트를 더했다.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/agenda_parser.dart';

void main() {
  const valid = '''
[
  {"agenda": "예산", "content": "검토", "discussions": ["A안"], "speakerPoints": [],
   "decision": "A안 채택", "completedItems": [], "actionItems": ["견적", "보고"]},
  {"agenda": "일정", "decision": null, "actionItems": []}
]''';

  test('정상 JSON을 읽고 order와 actionChecked를 채운다', () {
    final items = parseAgenda(valid);
    expect(items.map((e) => e.agenda), ['예산', '일정']);
    expect(items.map((e) => e.order), [0, 1]);
    expect(items[0].decision, 'A안 채택');
    expect(items[0].actionItems, ['견적', '보고']);
    expect(items[0].actionChecked, [false, false]);
    expect(items[1].decision, isNull);
  });

  test('```json 코드펜스로 감싼 응답도 읽는다', () {
    expect(parseAgenda('```json\n$valid\n```'), hasLength(2));
  });

  test('깨진 JSON이면 사용자용 오류', () {
    expect(
      () => parseAgenda('[{"agenda": '),
      throwsA(
        isA<UserFacingException>().having(
          (e) => e.message,
          'message',
          'AI 정리 결과를 읽지 못했습니다',
        ),
      ),
    );
  });

  test('빈 배열이면 사용자용 오류', () {
    expect(() => parseAgenda('[]'), throwsA(isA<UserFacingException>()));
  });

  test('배열 대신 객체가 오면 items 필드를 읽는다', () {
    expect(parseAgenda('{"items": $valid}'), hasLength(2));
  });

  test('문자열 배열에 null은 버리고 숫자는 문자열로 바꾼다', () {
    final items = parseAgenda(
      '[{"agenda": "x", "actionItems": [null, 3, "할 일"]}]',
    );
    expect(items.single.actionItems, ['3', '할 일']);
  });

  test('안건 제목의 번호 머리말을 뗀다', () {
    final items = parseAgenda('[{"agenda": "안건 2: 다음 방문 일정"}]');
    expect(items.single.agenda, '다음 방문 일정');
  });

  test('본문에 섞인 할 일·한 일 줄은 빼고, 할 일은 할 일 목록으로 옮긴다', () {
    final items = parseAgenda(r'''
[{"agenda":"배포","content":"배포 일정 논의\n할 일: 서버 점검","discussions":["금요일 배포","- 한 일: 디자인 수정","한 일주일 정도 걸린다"],"speakerPoints":["민수: 테스트 필요"],"decision":"금요일 배포","actionItems":["서버 점검","QA 요청"]}]
''');
    final a = items.single;
    expect(a.content, '배포 일정 논의');
    expect(a.discussions, ['금요일 배포', '한 일주일 정도 걸린다']);
    expect(a.actionItems, ['서버 점검', 'QA 요청']);
    expect(a.completedItems, isEmpty);
  });

  test('논의 내용은 상한까지만 읽고, 발언자별 정리는 버리고, 할 일은 자르지 않는다', () {
    final items = parseAgenda(
      '[{"agenda":"a","discussions":["1","2","3","4","5","6","7"],'
      '"speakerPoints":["a","b","c","d","e","f","g","h","i","j"],'
      '"actionItems":["1","2","3","4","5","6"]}]',
    );
    final a = items.single;
    expect(a.discussions, ['1', '2', '3', '4', '5']);
    expect(a.speakerPoints, isEmpty);
    expect(a.actionItems, hasLength(6));
  });
}
