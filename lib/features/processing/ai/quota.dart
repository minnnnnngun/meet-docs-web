import 'errors.dart';

/// Gemini 무료 등급의 하루 한도는 미국 태평양 시간 자정에 초기화된다.
/// 시간대 데이터 없이 미국 서머타임 규칙(3월 둘째 일요일 ~ 11월 첫째 일요일,
/// 현지 오전 2시 기준)으로 계산한다.
DateTime nextQuotaReset(DateTime now) {
  final utc = now.toUtc();
  for (var d = 0; d < 3; d++) {
    final day = DateTime.utc(utc.year, utc.month, utc.day + d);
    final reset = DateTime.utc(
      day.year,
      day.month,
      day.day,
      _isPacificDst(day) ? 7 : 8,
    );
    if (reset.isAfter(utc)) return reset;
  }
  throw StateError('unreachable');
}

bool _isPacificDst(DateTime dayUtc) {
  DateTime nthSunday(int month, int n) {
    final first = DateTime.utc(dayUtc.year, month);
    final offset = (DateTime.sunday - first.weekday) % 7;
    return DateTime.utc(dayUtc.year, month, 1 + offset + 7 * (n - 1));
  }

  final start = nthSunday(3, 2);
  final end = nthSunday(11, 1);
  final day = DateTime.utc(dayUtc.year, dayUtc.month, dayUtc.day);
  return !day.isBefore(start) && day.isBefore(end);
}

/// 한국 시간 "오후 5시" 같은 표기.
String kstClockLabel(DateTime utc) {
  final h = utc.toUtc().add(const Duration(hours: 9)).hour;
  final half = h < 12 ? '오전' : '오후';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$half $h12시';
}

String dailyLimitMessage(DateTime now) =>
    '오늘 AI 사용 한도를 모두 썼습니다. 한국 시간 ${kstClockLabel(nextQuotaReset(now))}에 초기화되니 그 뒤 다시 시도해 주세요';

/// SDK 오류 문구가 한도 초과면 RateLimitException, 아니면 null.
RateLimitException? rateLimitFromMessage(String message) {
  final m = message.toLowerCase();
  if (!(m.contains('429') ||
      m.contains('resource_exhausted') ||
      m.contains('quota'))) {
    return null;
  }
  final daily = m.contains('perday') || m.contains('per day');
  return RateLimitException(daily: daily);
}
