import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Adaptive Zetrax brand logo widget powered by `assets/images/logo.png`
/// with automatic Dark and Light mode contrast elevation.
class ZetraxBrandLogo extends StatelessWidget {
  const ZetraxBrandLogo({
    super.key,
    this.size = 72,
    this.showSurfaceBadge = true,
    this.borderRadius,
  });

  final double size;
  final bool showSurfaceBadge;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colors = context.colors;
    final radius = borderRadius ?? BorderRadius.circular(size * 0.26);

    final logoImage = Stack(
      alignment: Alignment.center,
      children: [
        if (!isDark)
          // Subtle ambient contrast shadow beneath the icy top glass stroke in Light Mode
          Transform.translate(
            offset: Offset(0, size * 0.025),
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: size * 0.045,
                sigmaY: size * 0.045,
              ),
              child: ColorFiltered(
                colorFilter: ColorFilter.mode(
                  const Color(0xFF0C2B3E).withValues(alpha: 0.24),
                  BlendMode.srcIn,
                ),
                child: Image.asset(
                  'assets/images/logo.png',
                  width: size * 0.82,
                  height: size * 0.82,
                  fit: BoxFit.contain,
                ),
              ),
            ),
          ),
        Image.asset(
          'assets/images/logo.png',
          width: showSurfaceBadge ? size * 0.80 : size,
          height: showSurfaceBadge ? size * 0.80 : size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      ],
    );

    if (!showSurfaceBadge) {
      return SizedBox(width: size, height: size, child: logoImage);
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark
              ? const [Color(0xFF13261E), Color(0xFF0A1410)]
              : const [Color(0xFFECF7F2), Color(0xFFD6ECE2)],
        ),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.12)
              : colors.brand.withValues(alpha: 0.16),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? const Color(0xFF1EE0B5).withValues(alpha: 0.18)
                : colors.brand.withValues(alpha: 0.14),
            blurRadius: size * 0.30,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: Center(child: logoImage),
    );
  }
}
