import 'package:web/web.dart' as web;

import 'theme_store_base.dart';

const _key = 'meetdocs_theme_mode';

class PlatformThemeStore implements ThemeStore {
  @override
  String? read() => web.window.localStorage.getItem(_key);
  @override
  void write(String value) => web.window.localStorage.setItem(_key, value);
}
