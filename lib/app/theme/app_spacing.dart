import 'package:flutter/painting.dart';

/// 8dp 间距体系 + 布局尺寸。
class AppSpacing {
  AppSpacing._();

  static const double x0 = 0;
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x5 = 20;
  static const double x6 = 24;
  static const double x8 = 32;
  static const double x10 = 40;

  /// 页面左右安全留白
  static const double screenH = 20;

  /// 主按钮高度 / 最小点击区
  static const double primaryButtonHeight = 54;
  static const double minTouchTarget = 48;

  /// 底部导航栏内容高度
  static const double bottomNavHeight = 64;
}

/// 圆角系统（12–16dp，大图 16–20dp）。
class AppRadius {
  AppRadius._();

  static const double small = 8;
  static const double medium = 12;
  static const double large = 16;
  static const double extraLarge = 24;

  static const Radius rSmall = Radius.circular(small);
  static const Radius rMedium = Radius.circular(medium);
  static const Radius rLarge = Radius.circular(large);

  static const BorderRadius allSmall = BorderRadius.all(rSmall);
  static const BorderRadius allMedium = BorderRadius.all(rMedium);
  static const BorderRadius allLarge = BorderRadius.all(rLarge);
  static const BorderRadius allExtraLarge = BorderRadius.all(Radius.circular(extraLarge));
}
