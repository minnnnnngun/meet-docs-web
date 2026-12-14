/// 테마 선택을 기억하는 곳(웹은 localStorage).
abstract class ThemeStore {
  String? read();
  void write(String value);
}
