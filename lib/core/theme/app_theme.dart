import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'app_color_palettes.dart';
import 'app_colors.dart';
import 'app_spacing.dart';
import 'app_typography.dart';

/// Builds coordinated Material 3 and Cupertino themes for `AdaptiveApp.router`
/// driven dynamically by any of the 12 [ZetraxColorPalette] themes.
abstract final class AppTheme {
  static ThemeData materialLight({
    bool highContrast = false,
    String paletteId = ZetraxPalettes.defaultId,
  }) {
    final palette = ZetraxPalettes.byId(paletteId);
    final c = palette.buildLight(highContrast: highContrast);
    return _buildMaterialTheme(Brightness.light, c);
  }

  static ThemeData materialDark({
    String paletteId = ZetraxPalettes.defaultId,
  }) {
    final palette = ZetraxPalettes.byId(paletteId);
    final c = palette.buildDark();
    return _buildMaterialTheme(Brightness.dark, c);
  }

  static CupertinoThemeData cupertinoLight({
    bool highContrast = false,
    String paletteId = ZetraxPalettes.defaultId,
  }) {
    final palette = ZetraxPalettes.byId(paletteId);
    final c = palette.buildLight(highContrast: highContrast);
    return CupertinoThemeData(
      brightness: Brightness.light,
      primaryColor: c.brand,
      primaryContrastingColor: Colors.white,
      scaffoldBackgroundColor: c.background,
      barBackgroundColor: c.background.withValues(alpha: 0.85),
      textTheme: CupertinoTextThemeData(
        primaryColor: c.brand,
        textStyle: AppTypography.body.copyWith(color: c.ink),
        navTitleTextStyle: AppTypography.bodyEmphasized.copyWith(color: c.ink),
        navLargeTitleTextStyle: AppTypography.largeTitle.copyWith(color: c.ink),
        actionTextStyle: AppTypography.body.copyWith(color: c.brand),
      ),
    );
  }

  static CupertinoThemeData cupertinoDark({
    String paletteId = ZetraxPalettes.defaultId,
  }) {
    final palette = ZetraxPalettes.byId(paletteId);
    final c = palette.buildDark();
    return CupertinoThemeData(
      brightness: Brightness.dark,
      primaryColor: c.brand,
      primaryContrastingColor: Colors.white,
      scaffoldBackgroundColor: c.background,
      barBackgroundColor: c.background.withValues(alpha: 0.85),
      textTheme: CupertinoTextThemeData(
        primaryColor: c.brand,
        textStyle: AppTypography.body.copyWith(color: c.ink),
        navTitleTextStyle: AppTypography.bodyEmphasized.copyWith(color: c.ink),
        navLargeTitleTextStyle: AppTypography.largeTitle.copyWith(color: c.ink),
        actionTextStyle: AppTypography.body.copyWith(color: c.brand),
      ),
    );
  }

  static ThemeData _buildMaterialTheme(Brightness brightness, ZetraxColors c) {
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: c.brand,
      onPrimary: Colors.white,
      primaryContainer: c.brandSoft,
      onPrimaryContainer: c.ink,
      secondary: c.brand,
      onSecondary: Colors.white,
      secondaryContainer: c.surfaceSecondary,
      onSecondaryContainer: c.ink,
      tertiary: c.warning,
      onTertiary: Colors.white,
      error: c.expense,
      onError: Colors.white,
      surface: c.surface,
      onSurface: c.ink,
      onSurfaceVariant: c.muted,
      outline: c.divider,
      outlineVariant: c.softAccent,
      scrim: c.scrim,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: c.background,
      dividerColor: c.divider,
      splashFactory: NoSplash.splashFactory,
      extensions: <ThemeExtension<dynamic>>[c],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.android: ZoomPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: AppTypography.bodyEmphasized.copyWith(color: c.ink),
      ),
      cardTheme: CardThemeData(
        color: c.surface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: const RoundedRectangleBorder(borderRadius: AppSpacing.brCard),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: AppSpacing.brSheet),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: c.brand,
          foregroundColor: Colors.white,
          elevation: 0,
          minimumSize: const Size.fromHeight(50),
          textStyle: AppTypography.bodyEmphasized,
          shape: const StadiumBorder(),
        ),
      ),
      textTheme: TextTheme(
        displayLarge: AppTypography.largeTitle.copyWith(color: c.ink),
        headlineMedium: AppTypography.title2.copyWith(color: c.ink),
        titleLarge: AppTypography.title3.copyWith(color: c.ink),
        titleMedium: AppTypography.bodyEmphasized.copyWith(color: c.ink),
        bodyLarge: AppTypography.body.copyWith(color: c.ink),
        bodyMedium: AppTypography.subheadline.copyWith(color: c.ink),
        bodySmall: AppTypography.footnote.copyWith(color: c.muted),
        labelSmall: AppTypography.caption.copyWith(color: c.muted),
      ),
    );
  }
}
