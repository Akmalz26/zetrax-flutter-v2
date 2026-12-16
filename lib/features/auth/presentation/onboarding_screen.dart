import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';
import 'splash_screen.dart';

/// 3-slide Onboarding flow (`PRD.md` §5.4 & §7).
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _pageIndex = 0;

  static const _slides = <({String badge, String title, String subtitle, IconData icon})>[
    (
      badge: 'CEPAT & ALAMI',
      title: 'Catat transaksi dalam hitungan detik',
      subtitle:
          'Gunakan keypad cepat, perintah suara Bahasa Indonesia, atau pindai foto struk belanja secara otomatis.',
      icon: CupertinoIcons.mic_fill,
    ),
    (
      badge: 'DISIPLIN TANPA STRES',
      title: 'Pantau dompet, anggaran & cicilan',
      subtitle:
          'Semua saldo bank, e-wallet, target tabungan, dan pengingat jatuh tempo tersaji jernih dalam satu layar Liquid Glass.',
      icon: CupertinoIcons.chart_pie_fill,
    ),
    (
      badge: 'CERDAS & TERENKRIPSI',
      title: 'Asisten AI pribadi & sinkronisasi cloud',
      subtitle:
          'Tanya kondisi keuanganmu kapan saja dengan proteksi Row Level Security di Supabase dan tetap lancar saat offline.',
      icon: CupertinoIcons.sparkles,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _completeOnboarding({required bool offlineGuest}) async {
    HapticFeedback.mediumImpact();
    try {
      if (offlineGuest) {
        await ref.read(financeRepositoryProvider).clearAllForGuest();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(SplashScreen.prefOnboardingDone, true);
      await prefs.setBool(SplashScreen.prefOfflineGuestMode, offlineGuest);
    } catch (_) {}
    if (!mounted) return;
    context.go(offlineGuest ? '/home' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Scaffold(
      backgroundColor: c.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPadding,
            vertical: 16,
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      const ZetraxBrandLogo(size: 36, showSurfaceBadge: true),
                      const SizedBox(width: 10),
                      Text(
                        'Zetrax',
                        style: AppTypography.headline.copyWith(color: c.ink),
                      ),
                    ],
                  ),
                  TextButton(
                    onPressed: () => _completeOnboarding(offlineGuest: true),
                    child: Text(
                      context.tr('Lewati', 'Skip'),
                      style: AppTypography.subheadline.copyWith(color: c.muted),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: _slides.length,
                  onPageChanged: (idx) {
                    HapticFeedback.selectionClick();
                    setState(() => _pageIndex = idx);
                  },
                  itemBuilder: (context, idx) {
                    final slide = _slides[idx];
                    return Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (idx == 0)
                          const ZetraxBrandLogo(
                            size: 124,
                            showSurfaceBadge: true,
                          )
                        else
                          Container(
                            width: 120,
                            height: 120,
                            decoration: BoxDecoration(
                              color: c.brandSoft,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: c.brand.withValues(alpha: 0.22),
                              ),
                            ),
                            child: Icon(slide.icon, size: 52, color: c.brand),
                          ),
                        const SizedBox(height: 32),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: c.brandSoft,
                            borderRadius: AppSpacing.brPill,
                          ),
                          child: Text(
                            slide.badge,
                            style: AppTypography.eyebrow.copyWith(
                              color: c.brand,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          slide.title,
                          textAlign: TextAlign.center,
                          style: AppTypography.title1.copyWith(color: c.ink),
                        ),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            slide.subtitle,
                            textAlign: TextAlign.center,
                            style: AppTypography.body.copyWith(
                              color: c.muted,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == _pageIndex;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: active ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? c.brand : c.softAccent,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: AdaptiveButton(
                  onPressed: () {
                    if (_pageIndex < _slides.length - 1) {
                      _pageController.nextPage(
                        duration: const Duration(milliseconds: 280),
                        curve: Curves.easeOutCubic,
                      );
                    } else {
                      _completeOnboarding(offlineGuest: false);
                    }
                  },
                  label: _pageIndex < _slides.length - 1
                      ? context.tr('Lanjut', 'Continue')
                      : context.tr(
                          'Masuk atau Buat Akun Cloud',
                          'Sign In or Create Cloud Account',
                        ),
                  color: c.brand,
                  textColor: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: () => _completeOnboarding(offlineGuest: true),
                child: Text(
                  context.tr(
                    'Coba Aplikasi Tanpa Akun (Mode Guest)',
                    'Try App Without Account (Guest Mode)',
                  ),
                  style: AppTypography.footnote.copyWith(color: c.brand),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
