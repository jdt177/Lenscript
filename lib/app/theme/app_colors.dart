import 'package:material_ui/material_ui.dart';

/// 一套完整的配色方案（深色 / 浅色）。
class AppPalette {
  const AppPalette({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceHigh,
    required this.divider,
    required this.primary,
    required this.primaryPressed,
    required this.primaryOn,
    required this.textPrimary,
    required this.textSecondary,
    required this.textTertiary,
    required this.accentCool,
    required this.success,
    required this.error,
    required this.warning,
    required this.scrim,
    required this.silverGradient,
    required this.cardBorder,
    required this.cardBorderStrong,
    required this.silverGlow,
  });

  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceHigh;
  final Color divider;
  final Color primary;
  final Color primaryPressed;
  final Color primaryOn;
  final Color textPrimary;
  final Color textSecondary;
  final Color textTertiary;
  final Color accentCool;
  final Color success;
  final Color error;
  final Color warning;
  final Color scrim;
  final List<Color> silverGradient;
  final Color cardBorder;
  final Color cardBorderStrong;
  final Color silverGlow;

  static const AppPalette dark = AppPalette(
    background: Color(0xFF191A1D),
    surface: Color(0xFF26282C),
    surfaceElevated: Color(0xFF393C42),
    surfaceHigh: Color(0xFF44474E),
    divider: Color(0xFF3A3D43),
    primary: Color(0xFFD4DAE3),
    primaryPressed: Color(0xFFC2C9D4),
    primaryOn: Color(0xFF141518),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFFA9AEB8),
    textTertiary: Color(0xFF767C86),
    accentCool: Color(0xFF9DB2C8),
    success: Color(0xFF66C48F),
    error: Color(0xFFFF746A),
    warning: Color(0xFFE5B45C),
    scrim: Color(0x99000000),
    silverGradient: <Color>[Color(0xFFE8ECF2), Color(0xFFD4DAE3)],
    cardBorder: Color(0x1FFFFFFF),
    cardBorderStrong: Color(0x33FFFFFF),
    silverGlow: Color(0x33D4DAE3),
  );

  static const AppPalette light = AppPalette(
    background: Color(0xFFF3F4F6),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFECEEF2),
    surfaceHigh: Color(0xFFE2E5EA),
    divider: Color(0xFFD8DCE3),
    primary: Color(0xFF2F343B),
    primaryPressed: Color(0xFF1F2329),
    primaryOn: Color(0xFFF7F8FA),
    textPrimary: Color(0xFF17181B),
    textSecondary: Color(0xFF5B6169),
    textTertiary: Color(0xFF8A9098),
    accentCool: Color(0xFF5B7FA6),
    success: Color(0xFF2E9E6B),
    error: Color(0xFFD9453D),
    warning: Color(0xFFB8791F),
    scrim: Color(0x66000000),
    silverGradient: <Color>[Color(0xFF4A5058), Color(0xFF2F343B)],
    cardBorder: Color(0x14000000),
    cardBorderStrong: Color(0x26000000),
    silverGlow: Color(0x332F343B),
  );
}

/// Lenscript 色彩入口。运行时通过 [palette] 在深色 / 浅色之间切换。
/// 所有颜色均来自设计 Token，禁止在业务代码里散落魔法色值。
class AppColors {
  AppColors._();

  static AppPalette palette = AppPalette.dark;

  static Color get background => palette.background;
  static Color get surface => palette.surface;
  static Color get surfaceElevated => palette.surfaceElevated;
  static Color get surfaceHigh => palette.surfaceHigh;
  static Color get divider => palette.divider;

  static Color get primary => palette.primary;
  static Color get primaryPressed => palette.primaryPressed;
  static Color get primaryOn => palette.primaryOn;

  static Color get textPrimary => palette.textPrimary;
  static Color get textSecondary => palette.textSecondary;
  static Color get textTertiary => palette.textTertiary;

  static Color get accentCool => palette.accentCool;
  static Color get success => palette.success;
  static Color get error => palette.error;
  static Color get warning => palette.warning;

  static Color get scrim => palette.scrim;

  // 固定用于照片上方，保证深浅主题下的文字对比度一致。
  static const Color photoScrim = Color(0xC7000000);
  static const Color onPhoto = Color(0xFFF5F5F7);

  static List<Color> get silverGradient => palette.silverGradient;
  static List<Color> get goldGradient => palette.silverGradient;
  static Color get cardBorder => palette.cardBorder;
  static Color get cardBorderStrong => palette.cardBorderStrong;
  static Color get silverGlow => palette.silverGlow;
  static Color get goldGlow => palette.silverGlow;
}
