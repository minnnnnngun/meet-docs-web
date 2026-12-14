import 'package:flutter/material.dart';

/// MeetDocs 색. 로고(하늘색 → 라벤더 → 연분홍 구슬)에서 뽑았다.
/// 다크/라이트에 따라 값이 바뀌는 getter다. [dark]는 앱 최상단에서 테마 모드에 맞춰 설정한다.
abstract final class WorkspaceColors {
  static bool dark = false;
  static Color _c(int light, int darkV) => Color(dark ? darkV : light);

  /// 강조 색(초록): 선택된 메뉴, 링크, 체크, 완료 표시.
  static Color get primary => _c(0xFF1F7A4A, 0xFF5CC98A);
  static Color get primaryDeep => _c(0xFF17603A, 0xFF8FDCAE);
  static Color get primarySoft => _c(0xFFE8F3EC, 0xFF1C3127);

  /// 주 버튼(검정 알약 모양). 다크에서는 흰색.
  static Color get strong => _c(0xFF141414, 0xFFF4F4F5);
  static Color get onStrong => _c(0xFFFFFFFF, 0xFF141414);

  static const sky = Color(0xFF7FB0EA);
  static const lavender = Color(0xFFA99DEB);
  static const pink = Color(0xFFE6A2CF);

  static Color get ink => _c(0xFF141414, 0xFFF4F4F5);
  static Color get muted => _c(0xFF6E6E73, 0xFFA1A1AA);
  static Color get canvas => _c(0xFFFFFFFF, 0xFF111113);
  static Color get line => _c(0xFFE9E9EB, 0xFF2C2C31);
  static Color get soft => _c(0xFFF5F5F6, 0xFF1C1C20);

  /// 삭제·실패 같은 위험 표시.
  static Color get danger => _c(0xFFB42318, 0xFFF28B82);
  static Color get dangerSoft => _c(0xFFFDECEA, 0xFF3A1F1F);

  static Color get surface => _c(0xFFFFFFFF, 0xFF18181B);

  /// 예전 배경 그라데이션(남은 곳 호환용). 새 디자인은 단색을 쓴다.
  static LinearGradient get heroGradient =>
      LinearGradient(colors: [soft, soft]);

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
        onPrimary: dark ? const Color(0xFF111113) : Colors.white,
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
    borderRadius: BorderRadius.circular(999),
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
        borderRadius: BorderRadius.circular(16),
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
        backgroundColor: WorkspaceColors.strong,
        foregroundColor: WorkspaceColors.onStrong,
        padding: const EdgeInsets.symmetric(horizontal: 20),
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
        foregroundColor: WorkspaceColors.ink,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        backgroundColor: WorkspaceColors.surface,
        side: BorderSide(color: WorkspaceColors.line),
        minimumSize: const Size(0, 44),
        shape: buttonShape,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: WorkspaceColors.primary,
        minimumSize: const Size(0, 44),
        shape: buttonShape,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      side: BorderSide(color: WorkspaceColors.muted, width: 1.4),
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
      fillColor: WorkspaceColors.surface,
      border: inputBorder(WorkspaceColors.line),
      enabledBorder: inputBorder(WorkspaceColors.line),
      focusedBorder: inputBorder(WorkspaceColors.ink, 1.4),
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
