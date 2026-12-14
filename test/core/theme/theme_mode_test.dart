import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meet_docs_web/core/theme/theme_mode_provider.dart';

class _MemoryStore implements ThemeStore {
  String? value;
  @override
  String? read() => value;
  @override
  void write(String v) => value = v;
}

void main() {
  test('저장된 값이 없으면 다크, light를 골라 뒀으면 라이트로 시작한다', () {
    final store = _MemoryStore();
    var c = ProviderContainer(
      overrides: [themeStoreProvider.overrideWithValue(store)],
    );
    expect(c.read(themeModeProvider), ThemeMode.dark);
    c.dispose();

    store.value = 'light';
    c = ProviderContainer(
      overrides: [themeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    expect(c.read(themeModeProvider), ThemeMode.light);
  });

  test('toggle은 모드를 바꾸고 선택을 저장한다', () {
    final store = _MemoryStore();
    final c = ProviderContainer(
      overrides: [themeStoreProvider.overrideWithValue(store)],
    );
    addTearDown(c.dispose);
    c.read(themeModeProvider.notifier).toggle();
    expect(c.read(themeModeProvider), ThemeMode.light);
    expect(store.value, 'light');
    c.read(themeModeProvider.notifier).toggle();
    expect(c.read(themeModeProvider), ThemeMode.dark);
    expect(store.value, 'dark');
  });
}
