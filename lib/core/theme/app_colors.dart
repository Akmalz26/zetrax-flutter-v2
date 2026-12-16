import 'package:flutter/material.dart';

/// Semantic color tokens derived from Zetrax Figma `Foundations` (iOS 26)
/// and paired with WCAG AA-compliant Dark Mode and High Contrast variants.
@immutable
class ZetraxColors extends ThemeExtension<ZetraxColors> {
  const ZetraxColors({
    required this.background,
    required this.surface,
    required this.surfaceSecondary,
    required this.brand,
    required this.brandSoft,
    required this.ink,
    required this.muted,
    required this.income,
    required this.expense,
    required this.warning,
    required this.lime,
    required this.softAccent,
    required this.divider,
    required this.scrim,
  });

  /// Primary screen background (`--mint: #E8F4EE` in Light, `#0B1410` in Dark)
  final Color background;

  /// Elevated content card surface (`--grays/white: #FFFFFF` in Light, `#141F1A` in Dark)
  final Color surface;

  /// Secondary subtle fill inside cards / filter sheets (`#E8F4EE` in Light, `#1B2B23` in Dark)
  final Color surfaceSecondary;

  /// Primary brand & balance card color (`--brand: #136F46` in Light, `#1B8A58` in Dark)
  final Color brand;

  /// Soft brand tint for selected badges/chips
  final Color brandSoft;

  /// Primary text color (`--ink: #14392D` in Light, `#ECFDF5` in Dark)
  final Color ink;

  /// Secondary / metadata text color (`--muted: #597267` in Light, `#94A89E` in Dark)
  final Color muted;

  /// Income indicator (`#136F46` in Light, `#4ADE80` in Dark)
  final Color income;

  /// Expense & destructive action (`--accents/red: #FF383C` in Light, `#F87171` in Dark)
  final Color expense;

  /// Warning / due installment (`--orange: #C77931` in Light, `#FBBF24` in Dark)
  final Color warning;

  /// Chart secondary slice (`--lime: #CFEA8D` in Light, `#A3E635` in Dark)
  final Color lime;

  /// Chart quaternary / track fill (`--soft: #D4E7DC` in Light, `#243A30` in Dark)
  final Color softAccent;

  /// Subtle row separator
  final Color divider;

  /// Modal backdrop scrim
  final Color scrim;

  /// Exact Figma Light palette (`LIGHT / iOS 26`)
  static const light = ZetraxColors(
    background: Color(0xFFE8F4EE),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFE8F4EE),
    brand: Color(0xFF136F46),
    brandSoft: Color(0xFFD7EFE2),
    ink: Color(0xFF14392D),
    muted: Color(0xFF597267),
    income: Color(0xFF136F46),
    expense: Color(0xFFFF383C),
    warning: Color(0xFFC77931),
    lime: Color(0xFFCFEA8D),
    softAccent: Color(0xFFD4E7DC),
    divider: Color(0xFFE6EFEA),
    scrim: Color(0x4214392D),
  );

  /// High-contrast Light palette when Accessibility High Contrast is active
  static const lightHighContrast = ZetraxColors(
    background: Color(0xFFE2F0E9),
    surface: Color(0xFFFFFFFF),
    surfaceSecondary: Color(0xFFD5E8DE),
    brand: Color(0xFF0D5937),
    brandSoft: Color(0xFFC6E8D6),
    ink: Color(0xFF0A221A),
    muted: Color(0xFF395046),
    income: Color(0xFF0D5937),
    expense: Color(0xFFD70015),
    warning: Color(0xFF9E5A1B),
    lime: Color(0xFFB5DA62),
    softAccent: Color(0xFFBDD8C9),
    divider: Color(0xFFC5D8CE),
    scrim: Color(0x660A221A),
  );

  /// Semantic Dark palette harmonized with Zetrax forest-mint identity
  static const dark = ZetraxColors(
    background: Color(0xFF0B1410),
    surface: Color(0xFF14201B),
    surfaceSecondary: Color(0xFF1C2D26),
    brand: Color(0xFF1E8E5A),
    brandSoft: Color(0xFF163828),
    ink: Color(0xFFECFDF5),
    muted: Color(0xFF93ACA0),
    income: Color(0xFF4ADE80),
    expense: Color(0xFFFF6961),
    warning: Color(0xFFF59E0B),
    lime: Color(0xFFB8E264),
    softAccent: Color(0xFF253B31),
    divider: Color(0xFF21342B),
    scrim: Color(0x73000000),
  );

  @override
  ZetraxColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceSecondary,
    Color? brand,
    Color? brandSoft,
    Color? ink,
    Color? muted,
    Color? income,
    Color? expense,
    Color? warning,
    Color? lime,
    Color? softAccent,
    Color? divider,
    Color? scrim,
  }) {
    return ZetraxColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceSecondary: surfaceSecondary ?? this.surfaceSecondary,
      brand: brand ?? this.brand,
      brandSoft: brandSoft ?? this.brandSoft,
      ink: ink ?? this.ink,
      muted: muted ?? this.muted,
      income: income ?? this.income,
      expense: expense ?? this.expense,
      warning: warning ?? this.warning,
      lime: lime ?? this.lime,
      softAccent: softAccent ?? this.softAccent,
      divider: divider ?? this.divider,
      scrim: scrim ?? this.scrim,
    );
  }

  @override
  ZetraxColors lerp(ThemeExtension<ZetraxColors>? other, double t) {
    if (other is! ZetraxColors) return this;
    return ZetraxColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceSecondary: Color.lerp(
        surfaceSecondary,
        other.surfaceSecondary,
        t,
      )!,
      brand: Color.lerp(brand, other.brand, t)!,
      brandSoft: Color.lerp(brandSoft, other.brandSoft, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      income: Color.lerp(income, other.income, t)!,
      expense: Color.lerp(expense, other.expense, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      lime: Color.lerp(lime, other.lime, t)!,
      softAccent: Color.lerp(softAccent, other.softAccent, t)!,
      divider: Color.lerp(divider, other.divider, t)!,
      scrim: Color.lerp(scrim, other.scrim, t)!,
    );
  }
}

extension ZetraxColorsBuildContext on BuildContext {
  ZetraxColors get colors {
    final ext = Theme.of(this).extension<ZetraxColors>();
    if (ext != null) return ext;
    final brightness = MediaQuery.platformBrightnessOf(this);
    if (brightness == Brightness.dark) return ZetraxColors.dark;
    if (MediaQuery.highContrastOf(this)) return ZetraxColors.lightHighContrast;
    return ZetraxColors.light;
  }

  bool get isDarkMode => Theme.of(this).brightness == Brightness.dark;

  bool get reduceMotion =>
      MediaQuery.maybeDisableAnimationsOf(this) ?? false;
}
