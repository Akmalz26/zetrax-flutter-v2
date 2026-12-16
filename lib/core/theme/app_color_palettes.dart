import 'package:flutter/material.dart';

import 'app_colors.dart';

/// Pure SOLID full-app color theme definition (`Light`, `High Contrast`, and `Dark`).
/// Zero gradients: every palette uses crisp, flat solid colors across cards, buttons,
/// badges, charts, and surfaces.
@immutable
class ZetraxColorPalette {
  const ZetraxColorPalette({
    required this.id,
    required this.name,
    required this.lightBrand,
    required this.darkBrand,
    required this.lightBg,
    required this.darkBg,
    required this.lightInk,
    required this.secondaryChart,
  });

  final String id;
  final String name;
  final Color lightBrand;
  final Color darkBrand;
  final Color lightBg;
  final Color darkBg;
  final Color lightInk;
  final Color secondaryChart;

  ZetraxColors buildLight({bool highContrast = false}) {
    if (id == 'emerald') {
      return highContrast ? ZetraxColors.lightHighContrast : ZetraxColors.light;
    }

    final brandColor = highContrast
        ? Color.lerp(lightBrand, Colors.black, 0.18)!
        : lightBrand;
    final bg = highContrast
        ? Color.lerp(lightBg, lightBrand, 0.06)!
        : lightBg;

    return ZetraxColors(
      background: bg,
      surface: const Color(0xFFFFFFFF),
      surfaceSecondary: Color.lerp(bg, brandColor, 0.04)!,
      brand: brandColor,
      brandSoft: Color.lerp(const Color(0xFFFFFFFF), brandColor, 0.14)!,
      ink: highContrast ? Color.lerp(lightInk, Colors.black, 0.35)! : lightInk,
      muted: Color.lerp(lightInk, const Color(0xFF78858E), 0.55)!,
      income: const Color(0xFF136F46),
      expense: highContrast ? const Color(0xFFD70015) : const Color(0xFFFF383C),
      warning: const Color(0xFFC77931),
      lime: secondaryChart,
      softAccent: Color.lerp(bg, brandColor, 0.14)!,
      divider: Color.lerp(bg, brandColor, 0.08)!,
      scrim: lightInk.withValues(alpha: highContrast ? 0.40 : 0.26),
    );
  }

  ZetraxColors buildDark() {
    if (id == 'emerald') {
      return ZetraxColors.dark;
    }

    final surface = Color.lerp(darkBg, const Color(0xFFFFFFFF), 0.055)!;
    final surfaceSec = Color.lerp(darkBg, darkBrand, 0.14)!;
    final brandSoft = Color.lerp(darkBg, darkBrand, 0.22)!;
    final ink = Color.lerp(const Color(0xFFF8FAFC), darkBrand, 0.05)!;
    final muted = Color.lerp(const Color(0xFF94A3B8), darkBrand, 0.10)!;

    return ZetraxColors(
      background: darkBg,
      surface: surface,
      surfaceSecondary: surfaceSec,
      brand: darkBrand,
      brandSoft: brandSoft,
      ink: ink,
      muted: muted,
      income: const Color(0xFF4ADE80),
      expense: const Color(0xFFFF6961),
      warning: const Color(0xFFF59E0B),
      lime: secondaryChart,
      softAccent: Color.lerp(darkBg, darkBrand, 0.20)!,
      divider: Color.lerp(darkBg, const Color(0xFFFFFFFF), 0.10)!,
      scrim: const Color(0x73000000),
    );
  }
}

abstract final class ZetraxPalettes {
  static const String storageKey = 'zetrax_color_palette_id';
  static const String defaultId = 'emerald';

  static const List<ZetraxColorPalette> all = <ZetraxColorPalette>[
    ZetraxColorPalette(
      id: 'emerald',
      name: 'Zamrud',
      lightBrand: Color(0xFF136F46),
      darkBrand: Color(0xFF1E8E5A),
      lightBg: Color(0xFFE8F4EE),
      darkBg: Color(0xFF0B1410),
      lightInk: Color(0xFF14392D),
      secondaryChart: Color(0xFFCFEA8D),
    ),
    ZetraxColorPalette(
      id: 'green_whatsapp',
      name: 'Hijau',
      lightBrand: Color(0xFF15803D),
      darkBrand: Color(0xFF22C55E),
      lightBg: Color(0xFFECF6EF),
      darkBg: Color(0xFF0B140E),
      lightInk: Color(0xFF123520),
      secondaryChart: Color(0xFF86EFAC),
    ),
    ZetraxColorPalette(
      id: 'teal',
      name: 'Toska',
      lightBrand: Color(0xFF0F766E),
      darkBrand: Color(0xFF14B8A6),
      lightBg: Color(0xFFE8F4F3),
      darkBg: Color(0xFF091414),
      lightInk: Color(0xFF113736),
      secondaryChart: Color(0xFF67E8F9),
    ),
    ZetraxColorPalette(
      id: 'cyan',
      name: 'Sian',
      lightBrand: Color(0xFF0E7490),
      darkBrand: Color(0xFF06B6D4),
      lightBg: Color(0xFFE8F4F8),
      darkBg: Color(0xFF091317),
      lightInk: Color(0xFF10313D),
      secondaryChart: Color(0xFFA5F3FC),
    ),
    ZetraxColorPalette(
      id: 'sky',
      name: 'Biru Langit',
      lightBrand: Color(0xFF0284C7),
      darkBrand: Color(0xFF38BDF8),
      lightBg: Color(0xFFE8F3FA),
      darkBg: Color(0xFF09121A),
      lightInk: Color(0xFF0E2E44),
      secondaryChart: Color(0xFFBAE6FD),
    ),
    ZetraxColorPalette(
      id: 'ocean',
      name: 'Biru',
      lightBrand: Color(0xFF1D4ED8),
      darkBrand: Color(0xFF3B82F6),
      lightBg: Color(0xFFEBF0FA),
      darkBg: Color(0xFF0A101D),
      lightInk: Color(0xFF12284C),
      secondaryChart: Color(0xFF93C5FD),
    ),
    ZetraxColorPalette(
      id: 'navy',
      name: 'Biru Dongker',
      lightBrand: Color(0xFF1E3A8A),
      darkBrand: Color(0xFF60A5FA),
      lightBg: Color(0xFFECEFFA),
      darkBg: Color(0xFF090E1A),
      lightInk: Color(0xFF111E45),
      secondaryChart: Color(0xFF93C5FD),
    ),
    ZetraxColorPalette(
      id: 'indigo',
      name: 'Nila',
      lightBrand: Color(0xFF4338CA),
      darkBrand: Color(0xFF6366F1),
      lightBg: Color(0xFFEEEBFA),
      darkBg: Color(0xFF0D0C1D),
      lightInk: Color(0xFF1E1B4B),
      secondaryChart: Color(0xFFA5B4FC),
    ),
    ZetraxColorPalette(
      id: 'violet',
      name: 'Ungu',
      lightBrand: Color(0xFF6D28D9),
      darkBrand: Color(0xFF8B5CF6),
      lightBg: Color(0xFFF1ECF9),
      darkBg: Color(0xFF120C1D),
      lightInk: Color(0xFF2E1065),
      secondaryChart: Color(0xFFD8B4FE),
    ),
    ZetraxColorPalette(
      id: 'fuchsia',
      name: 'Pink',
      lightBrand: Color(0xFFDB2777),
      darkBrand: Color(0xFFF472B6),
      lightBg: Color(0xFFFDF0F6),
      darkBg: Color(0xFF180A12),
      lightInk: Color(0xFF4A0E2A),
      secondaryChart: Color(0xFFFBCFE8),
    ),
    ZetraxColorPalette(
      id: 'rose',
      name: 'Merah',
      lightBrand: Color(0xFFDC2626),
      darkBrand: Color(0xFFEF4444),
      lightBg: Color(0xFFFEF0F0),
      darkBg: Color(0xFF190B0B),
      lightInk: Color(0xFF4C0D0D),
      secondaryChart: Color(0xFFFCA5A5),
    ),
    ZetraxColorPalette(
      id: 'maroon',
      name: 'Marun',
      lightBrand: Color(0xFF881337),
      darkBrand: Color(0xFFFB7185),
      lightBg: Color(0xFFF7ECEF),
      darkBg: Color(0xFF170A0E),
      lightInk: Color(0xFF3F0B1B),
      secondaryChart: Color(0xFFFECDD3),
    ),
    ZetraxColorPalette(
      id: 'coral',
      name: 'Oranye',
      lightBrand: Color(0xFFC2410C),
      darkBrand: Color(0xFFF97316),
      lightBg: Color(0xFFFBEFE9),
      darkBg: Color(0xFF18100B),
      lightInk: Color(0xFF451A08),
      secondaryChart: Color(0xFFFDBA74),
    ),
    ZetraxColorPalette(
      id: 'amber',
      name: 'Kuning',
      lightBrand: Color(0xFFCA8A04),
      darkBrand: Color(0xFFEAB308),
      lightBg: Color(0xFFFAF6E6),
      darkBg: Color(0xFF181509),
      lightInk: Color(0xFF423306),
      secondaryChart: Color(0xFFFEF08A),
    ),
    ZetraxColorPalette(
      id: 'olive',
      name: 'Zaitun',
      lightBrand: Color(0xFF3F6212),
      darkBrand: Color(0xFF84CC16),
      lightBg: Color(0xFFEEF5E4),
      darkBg: Color(0xFF0F1509),
      lightInk: Color(0xFF1E2E09),
      secondaryChart: Color(0xFFBEF264),
    ),
    ZetraxColorPalette(
      id: 'slate',
      name: 'Grafit',
      lightBrand: Color(0xFF334155),
      darkBrand: Color(0xFF64748B),
      lightBg: Color(0xFFEDF1F5),
      darkBg: Color(0xFF0D1117),
      lightInk: Color(0xFF0F172A),
      secondaryChart: Color(0xFF94A3B8),
    ),
  ];

  static ZetraxColorPalette byId(String? id) {
    if (id == null) return all.first;
    for (final p in all) {
      if (p.id == id) return p;
    }
    return all.first;
  }
}
