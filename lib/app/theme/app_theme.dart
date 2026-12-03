import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// 统一构建 Lenscript 的深色 / 浅色 Material 3 主题。
class AppTheme {
  AppTheme._();

  static ThemeData build({
    bool dark = true,
    String? fontFamily = AppTypography.font,
  }) {
    TextStyle f(TextStyle s) => fontFamily == null ? s : s.copyWith(fontFamily: fontFamily);

    final ColorScheme scheme = dark
        ? ColorScheme.dark(
            primary: AppColors.primary,
            onPrimary: AppColors.primaryOn,
            secondary: AppColors.accentCool,
            onSecondary: AppColors.primaryOn,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
            error: AppColors.error,
            onError: AppColors.primaryOn,
            outline: AppColors.divider,
          )
        : ColorScheme.light(
            primary: AppColors.primary,
            onPrimary: AppColors.primaryOn,
            secondary: AppColors.accentCool,
            onSecondary: AppColors.primaryOn,
            surface: AppColors.surface,
            onSurface: AppColors.textPrimary,
            error: AppColors.error,
            onError: AppColors.primaryOn,
            outline: AppColors.divider,
          );

    final TextTheme textTheme = AppTypography.buildTextTheme(family: fontFamily).apply(
      bodyColor: AppColors.textPrimary,
      displayColor: AppColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: dark ? Brightness.dark : Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.background,
      canvasColor: AppColors.background,
      fontFamily: fontFamily,
      textTheme: textTheme,
      splashFactory: InkSparkle.splashFactory,
      dividerColor: AppColors.divider,
      dividerTheme: DividerThemeData(
        color: AppColors.divider,
        thickness: 1,
        space: 1,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: AppColors.background,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        foregroundColor: AppColors.textPrimary,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        ),
        titleTextStyle: f(AppTypography.section.copyWith(
          fontSize: 18,
          color: AppColors.textPrimary,
        )),
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: AppColors.background,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.textTertiary,
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        showUnselectedLabels: true,
      ),
      iconTheme: IconThemeData(color: AppColors.textPrimary, size: 22),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.surfaceElevated,
        hintStyle: f(AppTypography.body.copyWith(color: AppColors.textTertiary)),
        labelStyle: f(AppTypography.body.copyWith(color: AppColors.textSecondary)),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x4,
          vertical: AppSpacing.x4,
        ),
        border: OutlineInputBorder(
          borderRadius: AppRadius.allMedium,
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMedium,
          borderSide: BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMedium,
          borderSide: BorderSide(color: AppColors.primary, width: 1.4),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMedium,
          borderSide: BorderSide(color: AppColors.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.allMedium,
          borderSide: BorderSide(color: AppColors.error, width: 1.4),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.primaryOn,
          minimumSize: const Size(AppSpacing.minTouchTarget, AppSpacing.primaryButtonHeight),
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMedium),
          textStyle: f(AppTypography.button.copyWith(color: AppColors.primaryOn)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          textStyle: f(AppTypography.button.copyWith(fontSize: 14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.textPrimary,
          side: BorderSide(color: AppColors.divider),
          minimumSize: const Size(AppSpacing.minTouchTarget, 44),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.allMedium),
          textStyle: f(AppTypography.bodyStrong),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: AppColors.surfaceElevated,
        selectedColor: AppColors.primary,
        disabledColor: AppColors.surface,
        labelStyle: f(AppTypography.chipLabel),
        secondaryLabelStyle: f(AppTypography.chipLabel.copyWith(color: AppColors.primaryOn)),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x3, vertical: 6),
        side: BorderSide(color: AppColors.divider),
        shape: const StadiumBorder(),
        showCheckmark: false,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.surfaceHigh,
        contentTextStyle: f(TextStyle(color: AppColors.textPrimary, fontSize: 13)),
        behavior: SnackBarBehavior.floating,
        actionTextColor: AppColors.primary,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: AppColors.primary,
        inactiveTrackColor: AppColors.divider,
        thumbColor: AppColors.primary,
        overlayColor: AppColors.goldGlow,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.primary : AppColors.textTertiary),
        trackColor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.selected) ? AppColors.goldGlow : AppColors.surfaceHigh),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.surfaceHigh,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: AppColors.surfaceElevated,
        modalBackgroundColor: AppColors.surfaceElevated,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.extraLarge)),
        ),
        showDragHandle: true,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.surfaceElevated,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.allLarge),
        titleTextStyle: f(AppTypography.section.copyWith(
          fontSize: 18,
          color: AppColors.textPrimary,
        )),
        contentTextStyle: f(AppTypography.body.copyWith(color: AppColors.textSecondary)),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
        },
      ),
    );
  }
}
