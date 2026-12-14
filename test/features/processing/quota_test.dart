import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/features/processing/ai/errors.dart';
import 'package:meet_docs_web/features/processing/ai/quota.dart';

void main() {
  group('nextQuotaReset (미국 태평양 시간 자정)', () {
    test('겨울(PST)에는 한국 시간 오후 5시', () {
      final r = nextQuotaReset(DateTime.utc(2026, 12, 14, 7, 50));
      expect(r, DateTime.utc(2026, 12, 14, 8));
      expect(kstClockLabel(r), '오후 5시');
    });

    test('여름(PDT)에는 한국 시간 오후 4시', () {
      final r = nextQuotaReset(DateTime.utc(2026, 7, 1, 3));
      expect(r, DateTime.utc(2026, 7, 1, 7));
      expect(kstClockLabel(r), '오후 4시');
    });

    test('초기화 직후면 다음 날 같은 시각', () {
      final r = nextQuotaReset(DateTime.utc(2026, 12, 14, 8, 1));
      expect(r, DateTime.utc(2026, 12, 15, 8));
    });
  });

  group('rateLimitFromMessage', () {
    test('하루 한도 문구면 daily', () {
      final e = rateLimitFromMessage(
        'Quota exceeded for metric: GenerateRequestsPerDayPerProjectPerModel-FreeTier',
      );
      expect(e?.daily, isTrue);
    });

    test('분당 한도/429면 daily 아님', () {
      expect(
        rateLimitFromMessage('429 RESOURCE_EXHAUSTED per minute')?.daily,
        isFalse,
      );
    });

    test('한도와 무관한 오류면 null', () {
      expect(rateLimitFromMessage('model not found'), isNull);
    });
  });

  test('하루 한도 안내에는 초기화 시각이 들어간다', () {
    expect(
      dailyLimitMessage(DateTime.utc(2026, 12, 14, 7, 50)),
      contains('오후 5시'),
    );
    expect(const RateLimitException(daily: true).daily, isTrue);
  });
}
