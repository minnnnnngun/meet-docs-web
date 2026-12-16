// v3 (2026-12-16): 정리 지시의 분량 상한 테스트를 더했다.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/meeting/model/meeting_model.dart';
import 'package:meet_docs_web/features/processing/ai/prompts.dart';

void main() {
  test('양식이 없으면 기본 양식(회의 안건, 안건 1~3, 기타)을 지시한다', () {
    final p = analyzePrompt('원문 내용', const []);
    for (final s in ['회의 안건', '안건 1', '안건 2', '안건 3', '기타', '원문 내용']) {
      expect(p, contains(s));
    }
  });

  test('맞춤 양식이면 제목을 입력 순서대로 지시한다', () {
    final p = analyzePrompt('원문', const ['예산', '채용', '일정']);
    expect(p.indexOf('예산') < p.indexOf('채용'), isTrue);
    expect(p.indexOf('채용') < p.indexOf('일정'), isTrue);
  });

  test('앞 조각의 끝부분을 받아쓰기 지시에 넣는다', () {
    expect(
      transcribePrompt(previousTail: '화자1: 그럼 다음'),
      contains('화자1: 그럼 다음'),
    );
    expect(transcribePrompt(), isNot(contains('이전 부분')));
  });

  test('참석자를 알려 주면 이름으로 정리하라고 지시한다', () {
    final p = analyzePrompt('원문', const [], participants: const ['홍길동', '김철수']);
    expect(p, contains('참석자: 홍길동, 김철수'));
  });

  test('참석자가 없으면 참석자 지시를 넣지 않는다', () {
    expect(analyzePrompt('원문', const []), isNot(contains('참석자:')));
  });

  test('안건 제목에 번호 머리말을 붙이지 말라고 지시한다', () {
    expect(analyzePrompt('원문', const []), contains('"안건 1:"'));
  });

  test('자주 쓰는 용어를 받아쓰기·정리 지시에 넣는다', () {
    const terms = ['MeetDocs', '구즉'];
    expect(
      transcribePrompt(terms: terms),
      allOf(contains('MeetDocs'), contains('구즉')),
    );
    expect(analyzePrompt('원문', const [], terms: terms), contains('MeetDocs'));
    expect(transcribePrompt(), isNot(contains('용어')));
    expect(analyzePrompt('원문', const []), isNot(contains('용어')));
  });

  test('기본 양식이면 번호만 있는 안건 제목을 쓰지 말라고 지시한다', () {
    expect(analyzePrompt('원문', const []), contains('번호만 쓰지 마세요'));
  });

  test('정리 지시에 분량 상한을 넣는다', () {
    final p = analyzePrompt('원문', const []);
    expect(p, contains('discussions: 최대 5개'));
    expect(p, contains('발언자별 정리는 하지 마세요'));
    expect(p, isNot(contains('speakerPoints(')));
    expect(p, contains('actionItems: 최대 5개'));
  });

  test('긴 회의 앞부분이면 앞부분만 정리하라고 지시한다', () {
    final p = analyzePrompt('원문', const [], firstPart: true);
    expect(p, contains('회의의 앞부분'));
    expect(p, isNot(contains('회의의 뒷부분')));
  });

  test('뒷부분이면 앞부분 정리를 알려 주고 같은 주제는 같은 제목을 쓰라고 지시한다', () {
    final p = analyzePrompt(
      '뒷 원문',
      const [],
      earlier: [AgendaItem(agenda: '서버 도입', order: 0, content: '견적 비교')],
    );
    expect(p, contains('회의의 뒷부분'));
    expect(p, contains('- 서버 도입: 견적 비교'));
    expect(p, contains('글자 그대로 똑같이'));
    expect(p.indexOf('서버 도입') < p.indexOf('뒷 원문'), isTrue);
  });
}
