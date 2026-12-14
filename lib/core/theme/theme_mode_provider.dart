import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'theme_store.dart';
import 'theme_store_base.dart';

export 'theme_store_base.dart';

final themeStoreProvider = Provider<ThemeStore>((ref) => PlatformThemeStore());

/// 라이트/다크 전환. 선택은 브라우저에 기억된다(기본: 라이트).
class ThemeModeNotifier extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ref.read(themeStoreProvider).read() == 'dark'
      ? ThemeMode.dark
      : ThemeMode.light;

  void set(ThemeMode mode) {
    state = mode;
    ref
        .read(themeStoreProvider)
        .write(mode == ThemeMode.dark ? 'dark' : 'light');
  }

  void toggle() =>
      set(state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
