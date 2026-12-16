import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/config/supabase_config.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';

/// Animated Splash Screen (`PRD.md` §6.1 & §5.2):
/// Renders Dark/Light adaptive `assets/images/logo.png` with scale + fade + soft glow,
/// checks session & onboarding state, and transitions in < 1.2s with zero white flash.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const String prefOnboardingDone = 'zetrax_onboarding_done';
  static const String prefOfflineGuestMode = 'zetrax_offline_guest_mode';

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnim;
  late final Animation<double> _fadeAnim;
  Timer? _routeTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _scaleAnim = Tween<double>(begin: 0.84, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
    _controller.forward();
    _bootstrapAndRoute();
  }

  Future<void> _bootstrapAndRoute() async {
    final stopwatch = Stopwatch()..start();
    String targetRoute = '/home';
    try {
      if (ref.read(initializeSupabaseInSplashProvider)) {
        await SupabaseConfig.ensureInitialized();
      }
      final session = SupabaseConfig.currentSession;
      if (session != null) {
        unawaited(ref.read(supabaseSyncServiceProvider).syncOnLoginOrRefresh());
        targetRoute = '/home';
      } else if (SupabaseConfig.isInitialized) {
        final prefs = await SharedPreferences.getInstance();
        final onboardingDone = prefs.getBool(SplashScreen.prefOnboardingDone) ?? false;
        final offlineMode = prefs.getBool(SplashScreen.prefOfflineGuestMode) ?? false;
        if (!onboardingDone) {
          targetRoute = '/onboarding';
        } else if (offlineMode) {
          targetRoute = '/home';
        } else {
          targetRoute = '/login';
        }
      }
    } catch (_) {
      targetRoute = '/home';
    }

    final remainingMs = (1100 - stopwatch.elapsedMilliseconds).clamp(250, 1100);
    _routeTimer = Timer(Duration(milliseconds: remainingMs), () {
      if (!mounted) return;
      context.go(targetRoute);
    });
  }

  @override
  void dispose() {
    _routeTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: c.background,
      body: Stack(
        fit: StackFit.expand,
        alignment: Alignment.center,
        children: [
          // Soft ambient emerald/cyan glow behind the Liquid Glass Z logo
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: const Alignment(0, -0.08),
                    radius: 0.72,
                    colors: [
                      (isDark ? const Color(0xFF1EE0B5) : c.brand)
                          .withValues(alpha: isDark ? 0.16 : 0.12),
                      c.background.withValues(alpha: 0.0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ScaleTransition(
                scale: _scaleAnim,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const ZetraxBrandLogo(
                      size: 112,
                      showSurfaceBadge: true,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Zetrax',
                      style: AppTypography.largeTitle.copyWith(
                        color: c.ink,
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Kelola uang dengan tenang & cerdas',
                      style: AppTypography.subheadline.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
