import 'dart:typed_data';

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

  group('adaptiveChunkCount: 동시 처리 자리를 꽉 채운다', () {
    int count(int sec) => adaptiveChunkCount(sec, concurrency: 3);

    test('12분이면 4분씩 3조각(한 번에 끝)', () {
      expect(count(720), 3);
    });

    test('1시간이면 7분 안쪽 조각 9개(3번)', () {
      expect(count(3600), 9);
      expect(3600 / count(3600), lessThanOrEqualTo(maxChunkSeconds));
    });

    test('21분 1초면 3조각으로는 7분을 넘으니 6조각', () {
      expect(count(1261), 6);
    });

    test('짧으면 1분 30초보다 잘게 쪼개지 않는다', () {
      expect(count(200), 2);
      expect(count(100), 1);
      expect(count(0), 0);
    });

    test('조각 길이는 항상 최소~최대 사이', () {
      for (var sec = minChunkSeconds; sec <= 7200; sec += 37) {
        final len = sec / count(sec);
        expect(len, lessThanOrEqualTo(maxChunkSeconds), reason: '$sec초');
        expect(len, greaterThanOrEqualTo(minChunkSeconds), reason: '$sec초');
      }
    });
  });

  group('quietChunkRanges: 말 사이 조용한 곳에서 자른다', () {
    const rate = 1000;

    Float32List loud(int seconds) =>
        Float32List(seconds * rate)..fillRange(0, seconds * rate, 0.5);

    test('목표 지점 근처의 조용한 구간에서 자르고 빈틈 없이 이어진다', () {
      // 600초 음성, 297~298초에만 조용한 구간(목표 300초에서 5초 안)
      final s = loud(600)..fillRange(297 * rate, 298 * rate, 0);
      final r = quietChunkRanges(s, rate, 2);
      expect(r, hasLength(2));
      expect(r.first.$1, 0);
      expect(r.last.$2, s.length);
      expect(r.first.$2, r.last.$1);
      expect(r.first.$2, inInclusiveRange(297 * rate, 298 * rate));
    });

    test('조용한 곳이 없으면 고르게 나눈 자리 근처에서 자른다', () {
      final r = quietChunkRanges(loud(900), rate, 3);
      expect(r, hasLength(3));
      for (final (i, (start, _)) in r.indexed.skip(1)) {
        expect(
          (start - 300 * rate * i).abs(),
          lessThanOrEqualTo(cutSearchSeconds * rate),
        );
      }
    });

    test('한 조각이면 통째로, 비었으면 빈 목록', () {
      expect(quietChunkRanges(loud(10), rate, 1), [(0, 10 * rate)]);
      expect(quietChunkRanges(Float32List(0), rate, 3), isEmpty);
    });
  });
}
