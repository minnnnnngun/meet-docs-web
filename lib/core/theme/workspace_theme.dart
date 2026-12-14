import 'package:flutter/material.dart';

/// MeetDocs 색. 로고(하늘색 → 라벤더 → 연분홍 구슬)에서 뽑았다.
/// 다크/라이트에 따라 값이 바뀌는 getter다. [dark]는 앱 최상단에서 테마 모드에 맞춰 설정한다.
abstract final class WorkspaceColors {
  static bool dark = false;
  static Color _c(int light, int darkV) => Color(dark ? darkV : light);

  /// 버튼·선택 표시 등 주 색(흰 글자 대비 4.5:1 이상).
  static Color get primary => _c(0xFF6656DB, 0xFF8B7DF0);
  static Color get primaryDeep => _c(0xFF4B3EBF, 0xFFB7AEFA);
  static Color get primarySoft => _c(0xFFEEEBFD, 0xFF2D2A52);

  static const sky = Color(0xFF7FB0EA);
  static const lavender = Color(0xFFA99DEB);
  static const pink = Color(0xFFE6A2CF);

  static Color get ink => _c(0xFF1E1B3A, 0xFFECEAFB);
  static Color get muted => _c(0xFF67648A, 0xFFA9A6C8);
  static Color get canvas => _c(0xFFF6F5FC, 0xFF14131F);
  static Color get line => _c(0xFFE6E3F4, 0xFF34314F);
  static Color get soft => _c(0xFFFBFAFF, 0xFF1D1B2E);

  /// 삭제·실패 같은 위험 표시.
  static Color get danger => _c(0xFFA32D2D, 0xFFF08A8A);
  static Color get dangerSoft => _c(0xFFFBE9E9, 0xFF3A2026);

  static Color get surface => _c(0xFFFFFFFF, 0xFF1A1829);

  /// 로고와 같은 흐름의 배경 그라데이션(글자는 ink).
  static LinearGradient get heroGradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: dark
        ? const [Color(0xFF1B2236), Color(0xFF211E3A), Color(0xFF2E1F33)]
        : const [Color(0xFFDDE9FB), Color(0xFFE9E3FC), Color(0xFFF9E4F1)],
  );

  /// 로고 색 그대로의 진한 그라데이션(장식용).
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sky, lavender, pink],
  );
}

ThemeData workspaceTheme({bool dark = false}) {
  WorkspaceColors.dark = dark;
  final scheme =
      ColorScheme.fromSeed(
        seedColor: WorkspaceColors.primary,
        brightness: dark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: WorkspaceColors.primary,
        onPrimary: dark ? const Color(0xFF14131F) : Colors.white,
        primaryContainer: WorkspaceColors.primarySoft,
        onPrimaryContainer: WorkspaceColors.primaryDeep,
        secondary: WorkspaceColors.primaryDeep,
        surface: WorkspaceColors.surface,
        onSurface: WorkspaceColors.ink,
        onSurfaceVariant: WorkspaceColors.muted,
        outline: WorkspaceColors.muted,
        outlineVariant: WorkspaceColors.line,
      );
  final base = ThemeData(
    colorScheme: scheme,
    useMaterial3: true,
    fontFamily: 'Pretendard',
    fontFamilyFallback: const ['NanumGothic'],
    scaffoldBackgroundColor: WorkspaceColors.canvas,
    dividerColor: WorkspaceColors.line,
    brightness: dark ? Brightness.dark : Brightness.light,
  );
  final buttonShape = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(12),
  );
  OutlineInputBorder inputBorder(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: WorkspaceColors.ink,
      displayColor: WorkspaceColors.ink,
    ),
    cardTheme: CardThemeData(
      color: WorkspaceColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: WorkspaceColors.line),
        borderRadius: BorderRadius.circular(18),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 0,
        minimumSize: const Size(0, 44),
        shape: buttonShape,
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 44),
        shape: buttonShape,
        textStyle: const TextStyle(
          fontFamily: 'Pretendard',
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: WorkspaceColors.primaryDeep,
        backgroundColor: WorkspaceColors.surface,
        side: BorderSide(color: WorkspaceColors.line),
        minimumSize: const Size(0, 44),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: WorkspaceColors.primaryDeep,
        minimumSize: const Size(0, 44),
        shape: buttonShape,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: BorderSide(color: WorkspaceColors.lavender, width: 1.6),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: WorkspaceColors.primary,
      linearTrackColor: WorkspaceColors.primarySoft,
      circularTrackColor: WorkspaceColors.primarySoft,
    ),
    listTileTheme: ListTileThemeData(
      titleTextStyle: TextStyle(
        fontFamily: 'Pretendard',
        fontFamilyFallback: ['NanumGothic'],
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: WorkspaceColors.soft,
      border: inputBorder(WorkspaceColors.line),
      enabledBorder: inputBorder(WorkspaceColors.line),
      focusedBorder: inputBorder(WorkspaceColors.primary, 1.6),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? WorkspaceColors.soft : WorkspaceColors.ink,
      contentTextStyle: TextStyle(
        color: dark ? WorkspaceColors.ink : Colors.white,
      ),
    ),
  );
}
