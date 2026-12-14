/// message를 그대로 사용자에게 보여 줘도 되는 오류.
class UserFacingException implements Exception {
  const UserFacingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Gemini 사용 한도 초과. [daily]면 하루 한도(초기화까지 기다려야 함),
/// 아니면 분당 한도(잠시 뒤 다시 하면 됨).
class RateLimitException implements Exception {
  const RateLimitException({this.daily = false});
  final bool daily;
  @override
  String toString() => 'AI 사용 한도를 넘었습니다';
}
