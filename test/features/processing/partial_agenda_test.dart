// v3 (2026-12-16): 새 테스트. 반쯤 온 정리 결과에서 완성된 안건 떼어내기.
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/partial_agenda.dart';

void main() {
  test('완성된 안건만 읽고, 쓰는 중인 안건은 제목만 알려 준다', () {
    const text =
        '[{"agenda":"배포 {일정}","content":"금요일 \\"배포\\"","discussions":[]},'
        '{"agenda":"디자인","content":"색상을';
    final p = readPartialAgenda(text);
    expect(p.finished.map((a) => a.agenda), ['배포 {일정}']);
    expect(p.finished.single.content, '금요일 "배포"');
    expect(p.drafting, '디자인');
  });

  test('아직 아무것도 없으면 빈 결과', () {
    final p = readPartialAgenda('```json\n[');
    expect(p.finished, isEmpty);
    expect(p.drafting, isNull);
  });

  test('제목이 아직 안 나왔으면 쓰는 중 제목은 빈 글', () {
    final p = readPartialAgenda('[{"agen');
    expect(p.finished, isEmpty);
    expect(p.drafting, isNull);
  });

  test('앞부분·뒷부분 글을 이어 붙이면 같은 제목 안건은 하나로 보여 준다', () {
    final p = readPartialAgenda(
      '[{"agenda": "예산", "content": "앞"}]\n[{"agenda": "예산", "content": "뒤"},',
    );
    expect(p.finished.single.content, '앞 뒤');
  });
}
