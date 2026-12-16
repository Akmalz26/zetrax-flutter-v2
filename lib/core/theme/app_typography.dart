import 'package:flutter/widgets.dart';

/// Zetrax typography scale matching Figma `Foundations` (`SF Pro • 34 / 22 / 17 / 13`).
/// Uses the native Apple system font family on iOS/macOS and clean platform sans on Android.
abstract final class AppTypography {
  static const List<FontFeature> _tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// 34pt Bold — Large Title & Hero Amounts (`Rp 1.250.000`, `Halo, Al`)
  static const TextStyle largeTitle = TextStyle(
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 41 / 34,
    letterSpacing: 0.4,
  );

  /// 28pt Bold — Onboarding & Auth Hero Titles (Apple HIG Title 1)
  static const TextStyle title1 = TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 34 / 28,
    letterSpacing: -0.35,
  );

  /// 22pt Bold — Sheet Titles & Keypad Digits (`Filter transaksi`, `1–9`)
  static const TextStyle title2 = TextStyle(
    fontSize: 22,
    fontWeight: FontWeight.w700,
    height: 28 / 22,
    letterSpacing: -0.26,
  );

  /// 20pt Semibold — Card Section Titles (`Arus kas`, `Ke mana uangmu pergi?`)
  static const TextStyle title3 = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 25 / 20,
    letterSpacing: -0.45,
  );

  /// 17pt Semibold — Headline (Apple HIG Headline)
  static const TextStyle headline = bodyEmphasized;

  /// 17pt Semibold — Emphasized Body, Buttons, Inline Toolbar Titles
  static const TextStyle bodyEmphasized = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 22 / 17,
    letterSpacing: -0.43,
  );

  /// 17pt Regular — Primary List Titles (`Makan siang`, `Gaji Desember`)
  static const TextStyle body = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w400,
    height: 22 / 17,
    letterSpacing: -0.43,
  );

  /// 15pt Regular — Subheadline, Form Labels & Trailing Amounts
  static const TextStyle subheadline = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 20 / 15,
    letterSpacing: -0.23,
  );

  /// 15pt Semibold — Emphasized Subheadline
  static const TextStyle subheadlineEmphasized = TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 20 / 15,
    letterSpacing: -0.23,
  );

  /// 13pt Regular — Footnote, Subtitles, Day Headers, Filter Chips
  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 18 / 13,
    letterSpacing: -0.08,
  );

  /// 13pt Semibold — Emphasized Footnote
  static const TextStyle footnoteEmphasized = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 18 / 13,
    letterSpacing: -0.08,
  );

  /// 12pt Regular — Caption1, Chart Axis Labels, Category Grid Labels
  static const TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 16 / 12,
    letterSpacing: 0,
  );

  /// 12pt Bold — Eyebrow Header (`ZETRAX`)
  static const TextStyle eyebrow = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 16 / 12,
    letterSpacing: 0.6,
  );

  /// Helper to enforce tabular figures on currency & numeric strings
  static List<FontFeature> get tabularFigures => _tabularFeatures;
}

extension TabularTextStyle on TextStyle {
  /// Returns a copy of this [TextStyle] with `tabularFigures` enabled
  /// so currency columns and count-up animations never jitter horizontally.
  TextStyle get tabular => copyWith(fontFeatures: AppTypography.tabularFigures);

  TextStyle withColor(Color color) => copyWith(color: color);
}
