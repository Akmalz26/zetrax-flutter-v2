import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

/// Renders the iOS 26 Large Title block (`ZETRAX` eyebrow + 34pt Bold title)
/// matching Figma `01 · Beranda` & `05 · Transaksi`, smoothly fading as the user scrolls
/// so the inline title in the native Liquid Glass toolbar takes over (`02 · Beranda — ringkas`).
class CollapsingLargeHeader extends StatelessWidget {
  const CollapsingLargeHeader({
    super.key,
    required this.largeTitle,
    this.subtitle,
    this.eyebrow = 'ZETRAX',
    this.scrollOffset = 0,
    this.collapseThreshold = 56,
  });

  final String largeTitle;
  final String? subtitle;
  final String eyebrow;
  final double scrollOffset;
  final double collapseThreshold;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    // On iOS 26 with native fixed toolbar, align `ZETRAX` eyebrow inline with the
    // top-right circular Liquid Glass buttons (`bell` & `ellipsis`), matching Figma `01 · Beranda`.
    final needsTopToolbarClearance = PlatformInfo.isIOS26OrHigher();
    final topPadding = needsTopToolbarClearance ? (topSafe + 8) : 12.0;

    return SliverToBoxAdapter(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          topPadding,
          AppSpacing.screenPadding,
          AppSpacing.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              eyebrow,
              style: AppTypography.eyebrow.copyWith(color: c.muted),
            ),
            const SizedBox(height: 4),
            Text(
              largeTitle,
              style: AppTypography.largeTitle.copyWith(color: c.ink),
            ),
            if (subtitle != null && subtitle!.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                subtitle!,
                style: AppTypography.subheadline.copyWith(color: c.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
