import 'theme_store_base.dart';

/// 브라우저 밖(테스트 등)에서는 기억하지 않는다.
class PlatformThemeStore implements ThemeStore {
  @override
  String? read() => null;
  @override
  void write(String value) {}
}
