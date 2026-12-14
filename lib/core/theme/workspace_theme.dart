import 'package:flutter/material.dart';

/// MeetDocs 색. 로고(하늘색 → 라벤더 → 연분홍 구슬)에서 뽑았다.
abstract final class WorkspaceColors {
  /// 버튼·선택 표시 등 주 색(흰 글자 대비 4.5:1 이상).
  static const primary = Color(0xFF6656DB);
  static const primaryDeep = Color(0xFF4B3EBF);
  static const primarySoft = Color(0xFFEEEBFD);

  static const sky = Color(0xFF7FB0EA);
  static const lavender = Color(0xFFA99DEB);
  static const pink = Color(0xFFE6A2CF);

  static const ink = Color(0xFF1E1B3A);
  static const muted = Color(0xFF67648A);
  static const canvas = Color(0xFFF6F5FC);
  static const line = Color(0xFFE6E3F4);
  static const soft = Color(0xFFFBFAFF);

  /// 로고와 같은 흐름의 밝은 배경 그라데이션(글자는 ink).
  static const heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFDDE9FB), Color(0xFFE9E3FC), Color(0xFFF9E4F1)],
  );

  /// 로고 색 그대로의 진한 그라데이션(장식용).
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [sky, lavender, pink],
  );
}

ThemeData workspaceTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: WorkspaceColors.primary)
      .copyWith(
        primary: WorkspaceColors.primary,
        onPrimary: Colors.white,
        primaryContainer: WorkspaceColors.primarySoft,
        onPrimaryContainer: WorkspaceColors.primaryDeep,
        secondary: WorkspaceColors.primaryDeep,
        surface: Colors.white,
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
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: WorkspaceColors.line),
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
        backgroundColor: Colors.white,
        side: const BorderSide(color: WorkspaceColors.line),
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
      side: const BorderSide(color: WorkspaceColors.lavender, width: 1.6),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: WorkspaceColors.primary,
      linearTrackColor: WorkspaceColors.primarySoft,
      circularTrackColor: WorkspaceColors.primarySoft,
    ),
    listTileTheme: const ListTileThemeData(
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
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: WorkspaceColors.ink,
    ),
  );
}
