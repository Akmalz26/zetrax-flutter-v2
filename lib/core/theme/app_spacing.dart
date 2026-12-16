import 'package:flutter/widgets.dart';

/// Spacing, corner radii, and responsive layout constants from Figma `Foundations`
/// (`Spasi 8 · 12 · 16 · 20 · 24 · 32`) and `PRD.md` §5.2.
abstract final class AppSpacing {
  static const double s4 = 4;
  static const double s8 = 8;
  static const double s12 = 12;
  static const double s16 = 16;
  static const double s20 = 20;
  static const double s24 = 24;
  static const double s32 = 32;

  /// Horizontal screen margin (`20pt` in Figma `393 - 2*20 = 353pt`)
  static const double screenPadding = 20;

  /// Corner radii matching Figma frames
  static const double rHero = 28; // Total Saldo card, Detail hero card
  static const double rSheet = 32; // Filter & Add Transaction modal sheets
  static const double rCard = 24; // Standard section cards & grouped day lists
  static const double rCompact = 20; // Category selector tile, transaction summary strip
  static const double rChip = 18; // Filter pills
  static const double rKeypad = 14; // Numeric keypad keys, filter checklist rows
  static const double rPill = 999; // Capsule buttons

  static const BorderRadius brHero = BorderRadius.all(Radius.circular(rHero));
  static const BorderRadius brSheet = BorderRadius.vertical(
    top: Radius.circular(rSheet),
  );
  static const BorderRadius brCard = BorderRadius.all(Radius.circular(rCard));
  static const BorderRadius brCompact = BorderRadius.all(
    Radius.circular(rCompact),
  );
  static const BorderRadius brChip = BorderRadius.all(Radius.circular(rChip));
  static const BorderRadius brKeypad = BorderRadius.all(
    Radius.circular(rKeypad),
  );
  static const BorderRadius brPill = BorderRadius.all(Radius.circular(rPill));

  /// Responsive width breakpoints (PRD §5.2)
  static const double compactMaxWidth = 600;
  static const double mediumMaxWidth = 840;
  static const double contentMaxConstraint = 640;

  /// Bottom scroll clearance so FAB (60pt) + Native Floating Tab Bar never cover content
  static const double bottomScrollClearance = 176;
}
