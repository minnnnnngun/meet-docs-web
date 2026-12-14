/// message를 그대로 사용자에게 보여 줘도 되는 오류.
class UserFacingException implements Exception {
  const UserFacingException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Gemini 사용 한도 초과(무료 등급 분당·일일 한도).
class RateLimitException implements Exception {
  const RateLimitException();
  @override
  String toString() => 'AI 사용 한도를 넘었습니다';
}
