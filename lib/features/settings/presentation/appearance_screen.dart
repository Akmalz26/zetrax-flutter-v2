import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_color_palettes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';

/// Halaman Tampilan (`Appearance`) yang dibuka dari menu Pengaturan:
/// Mengatur Mode Tampilan (Sistem / Terang / Gelap) dan 16 pilihan Tema Warna SOLID
/// untuk seluruh aplikasi (tanpa gradien).
class AppearanceScreen extends ConsumerWidget {
  const AppearanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final pref = ref.watch(userPreferencesProvider).asData?.value;
    final themeModeStr = pref?.themeMode ?? 'system';
    final activePalette = ref.watch(activeColorPaletteProvider);

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Tampilan', 'Appearance'),
        useNativeToolbar: true,
      ),
      body: ListView(
        physics: PlatformInfo.isIOS
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          topPad,
          AppSpacing.screenPadding,
          40,
        ),
        children: [
          // 1. Live Solid Preview Strip
          StaggeredEntrance(
            index: 0,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.brand, // Pure solid color, zero gradient
                borderRadius: AppSpacing.brCard,
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.18),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.palette_outlined,
                      color: Colors.white,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Tema ${activePalette.name}',
                            '${activePalette.name} Theme',
                          ),
                          style: AppTypography.bodyEmphasized.copyWith(
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(
                            'Warna solid diterapkan ke seluruh aplikasi',
                            'Solid color applied across the entire app',
                          ),
                          style: AppTypography.caption.copyWith(
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 2. Mode Tampilan (Sistem / Terang / Gelap) with crisp Line Icons
          StaggeredEntrance(
            index: 1,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 6, bottom: 8),
                  child: Text(
                    context.tr('MODE LAYAR', 'DISPLAY MODE'),
                    style: AppTypography.eyebrow.copyWith(color: c.muted),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppSpacing.brCard,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final entry in [
                        (
                          'system',
                          context.tr('Otomatis (Ikuti Sistem)', 'Automatic (System)'),
                          CupertinoIcons.device_phone_portrait,
                          true,
                        ),
                        (
                          'light',
                          context.tr('Mode Terang', 'Light Mode'),
                          CupertinoIcons.sun_max,
                          true,
                        ),
                        (
                          'dark',
                          context.tr('Mode Gelap', 'Dark Mode'),
                          CupertinoIcons.moon,
                          false,
                        ),
                      ])
                        _ModeOptionRow(
                          label: entry.$2,
                          icon: entry.$3,
                          selected: themeModeStr == entry.$1,
                          showDivider: entry.$4,
                          onTap: () {
                            ref
                                .read(financeRepositoryProvider)
                                .updateUserPreferences(themeMode: entry.$1);
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // 3. Pilihan Tema Warna Solid (16 Warna Solid, Tanpa Gradien!)
          StaggeredEntrance(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          context.tr('WARNA TEMA SOLID', 'SOLID THEME COLORS'),
                          style: AppTypography.eyebrow.copyWith(color: c.muted),
                        ),
                      ),
                      Text(
                        '${ZetraxPalettes.all.length} ${context.tr('Warna', 'Colors')}',
                        style: AppTypography.caption.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppSpacing.brCard,
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: ZetraxPalettes.all.length,
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 4,
                      mainAxisSpacing: 16,
                      crossAxisSpacing: 10,
                      childAspectRatio: 0.85,
                    ),
                    itemBuilder: (context, idx) {
                      final palette = ZetraxPalettes.all[idx];
                      final isSelected = palette.id == activePalette.id;
                      final solidSwatch =
                          isDark ? palette.darkBrand : palette.lightBrand;

                      return InteractiveTapScale(
                        pressedScale: 0.90,
                        onTap: () {
                          HapticFeedback.mediumImpact();
                          ref
                              .read(appColorPaletteIdProvider.notifier)
                              .selectPalette(palette.id);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutBack,
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected
                                      ? solidSwatch
                                      : Colors.transparent,
                                  width: 2.2,
                                ),
                              ),
                              child: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  color: solidSwatch, // PURE SOLID COLOR
                                  shape: BoxShape.circle,
                                ),
                                child: AnimatedScale(
                                  scale: isSelected ? 1.0 : 0.0,
                                  duration: const Duration(milliseconds: 200),
                                  curve: Curves.easeOutBack,
                                  child: const Icon(
                                    CupertinoIcons.checkmark_alt,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              palette.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: AppTypography.caption.copyWith(
                                fontSize: 11.5,
                                color: isSelected ? c.brand : c.muted,
                                fontWeight: isSelected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeOptionRow extends StatelessWidget {
  const _ModeOptionRow({
    required this.label,
    required this.icon,
    required this.selected,
    required this.showDivider,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      children: [
        InteractiveTapScale(
          pressedScale: 0.985,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
            child: Row(
              children: [
                Icon(icon, size: 22, color: c.ink),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    label,
                    style: AppTypography.body.copyWith(
                      color: c.ink,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
                AnimatedScale(
                  scale: selected ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutBack,
                  child: Icon(
                    CupertinoIcons.checkmark_alt,
                    size: 19,
                    color: c.brand,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
      ],
    );
  }
}
