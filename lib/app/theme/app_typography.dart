import 'package:material_ui/material_ui.dart';

/// 字号与字重系统。中文优先思源黑体 / 系统 sans-serif，不使用 Arial。
/// 文本颜色不在此写死，由 Theme 的默认文本色（随深/浅色切换）继承。
class AppTypography {
  AppTypography._();

  static const String font = 'NotoSansSC';

  static const TextStyle display = TextStyle(
    fontFamily: font,
    fontSize: 30,
    height: 1.15,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.4,
  );

  static const TextStyle title = TextStyle(
    fontFamily: font,
    fontSize: 24,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
  );

  static const TextStyle section = TextStyle(
    fontFamily: font,
    fontSize: 18,
    height: 1.3,
    fontWeight: FontWeight.w700,
  );

  static const TextStyle body = TextStyle(
    fontFamily: font,
    fontSize: 14,
    height: 1.5,
    fontWeight: FontWeight.w400,
  );

  static const TextStyle bodyStrong = TextStyle(
    fontFamily: font,
    fontSize: 14,
    height: 1.45,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle button = TextStyle(
    fontFamily: font,
    fontSize: 16,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.2,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: font,
    fontSize: 12,
    height: 1.4,
    fontWeight: FontWeight.w500,
  );

  static const TextStyle label = TextStyle(
    fontFamily: font,
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  static const TextStyle chipLabel = TextStyle(
    fontFamily: font,
    fontSize: 13,
    height: 1.1,
    fontWeight: FontWeight.w600,
  );

  static TextTheme buildTextTheme({String? family}) {
    final TextTheme base = Typography.material2021().white;
    return base.copyWith(
      displayLarge: display,
      headlineMedium: display,
      headlineSmall: title,
      titleLarge: section,
      titleMedium: bodyStrong,
      bodyLarge: body,
      bodyMedium: body,
      bodySmall: caption,
      labelLarge: button,
      labelMedium: label,
      labelSmall: caption,
    );
  }
}
