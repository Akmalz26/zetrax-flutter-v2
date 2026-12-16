import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/app_l10n.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/formatters.dart';
import '../shared/providers/app_providers.dart';
import 'router.dart';

class ZetraxApp extends ConsumerWidget {
  const ZetraxApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final themeMode = ref.watch(appThemeModeProvider);
    final paletteId = ref.watch(appColorPaletteIdProvider);
    final localeCode = ref.watch(appLocaleCodeProvider);
    final currencyCode = ref.watch(appCurrencyCodeProvider);
    final ratesSnapshot = ref.watch(exchangeRatesProvider);
    final liveRate = currencyCode == 'IDR'
        ? 1.0
        : ratesSnapshot.rateBetween(from: 'IDR', to: currencyCode);

    CurrencyFormatter.setActiveCurrency(
      currencyCode,
      rateFromIdr: liveRate,
    );
    DateFormatter.setActiveLocale(localeCode);

    return AdaptiveApp.router(
      title: 'Zetrax',
      routerConfig: router,
      themeMode: themeMode,
      locale: localeCode == 'en'
          ? const Locale('en', 'US')
          : const Locale('id', 'ID'),
      materialLightTheme: AppTheme.materialLight(paletteId: paletteId),
      materialDarkTheme: AppTheme.materialDark(paletteId: paletteId),
      cupertinoLightTheme: AppTheme.cupertinoLight(paletteId: paletteId),
      cupertinoDarkTheme: AppTheme.cupertinoDark(paletteId: paletteId),
      material: (_, _) => MaterialAppData(
        debugShowCheckedModeBanner: false,
        highContrastTheme: AppTheme.materialLight(
          highContrast: true,
          paletteId: paletteId,
        ),
      ),
      cupertino: (_, _) => const CupertinoAppData(
        debugShowCheckedModeBanner: false,
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final reduceMotion = mediaQuery.disableAnimations;
        final effectiveDark = themeMode == ThemeMode.dark ||
            (themeMode == ThemeMode.system &&
                mediaQuery.platformBrightness == Brightness.dark);
        final matTheme = effectiveDark
            ? AppTheme.materialDark(paletteId: paletteId)
            : AppTheme.materialLight(
                highContrast: mediaQuery.highContrast,
                paletteId: paletteId,
              );
        final clampedScaler = mediaQuery.textScaler.clamp(
          minScaleFactor: 0.85,
          maxScaleFactor: 1.4,
        );

        return AppLocaleScope(
          localeCode: localeCode,
          child: MediaQuery(
            data: mediaQuery.copyWith(textScaler: clampedScaler),
            child: AnimatedTheme(
              data: matTheme,
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 200),
              curve: Curves.easeOutCubic,
              child: Material(
                type: MaterialType.transparency,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
      },
    );
  }
}
