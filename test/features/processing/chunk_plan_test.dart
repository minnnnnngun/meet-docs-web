import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/audio/chunk_plan.dart';

void main() {
  test('700초를 300초 단위로 나누면 마지막 조각은 남은 길이', () {
    expect(chunkRanges(16000 * 700, 16000), [
      (0, 4800000),
      (4800000, 9600000),
      (9600000, 11200000),
    ]);
  });

  test('딱 나누어떨어지면 빈 조각을 만들지 않는다', () {
    expect(chunkRanges(16000 * 600, 16000), [(0, 4800000), (4800000, 9600000)]);
  });

  test('샘플이 없으면 빈 목록', () {
    expect(chunkRanges(0, 16000), isEmpty);
  });
}
