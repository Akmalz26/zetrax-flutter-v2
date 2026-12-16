import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/app/router.dart';
import 'package:zetrax/core/theme/app_colors.dart';
import 'package:zetrax/core/theme/app_spacing.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/models/finance_models.dart';
import 'package:zetrax/data/remote/zetrax_ai_service.dart';
import 'package:zetrax/features/transactions/presentation/transaction_form_sheet.dart';
import 'package:zetrax/shared/providers/app_providers.dart';
import 'package:zetrax/shared/widgets/smart_capture_preview_sheet.dart';

/// Fast, deterministic financial AI service for smooth launch-video capture.
class _ShowcaseAiService extends ZetraxAiService {
  @override
  Future<AiChatReply> sendChatMessage({
    required String message,
    required Map<String, dynamic> financialContext,
    List<AiChatTurn> history = const <AiChatTurn>[],
    bool isShortInsight = false,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 1100));
    return const AiChatReply(
      reply: 'Ringkasan arus kas bulan ini terlihat sehat! Pemasukanmu masih '
          'surplus dibanding pengeluaran.\n\n'
          '3 saran hemat praktis:\n'
          '1. Kategori Makan & Minum sudah mencapai 72% anggaran — coba batasi '
          'jajan kopi di hari kerja untuk hemat ±Rp350.000/bulan.\n'
          '2. Alokasikan Rp500.000 otomatis ke Dana Darurat tepat setelah gajian.\n'
          '3. Sisihkan dana cicilan 3 hari sebelum jatuh tempo agar bebas denda.',
      modelUsed: 'gemini-2.5-flash',
      modelDisplayName: 'Zetrax AI · Gemini 2.5 Flash',
      rolledFrom: <String>[],
    );
  }
}

/// Thin HTTP client talking to `scripts/capture_bridge.py` on macOS host.
class _CaptureBridge {
  static const int _port = 48999;
  final HttpClient _client = HttpClient();

  Future<void> _post(String path) async {
    try {
      final req = await _client.postUrl(Uri.parse('http://127.0.0.1:$_port$path'));
      final resp = await req.close();
      await resp.drain<void>();
    } catch (e) {
      debugPrint('[showcase] Bridge warning ($path): $e');
    }
  }

  Future<void> screenshot(String name) => _post('/screenshot?name=$name');
  Future<void> startVideo(String name) => _post('/video/start?name=$name');
  Future<void> stopVideo() => _post('/video/stop');
  Future<void> setAppearance(String mode) => _post('/appearance?mode=$mode');
}

/// Pumps real frames at ~60fps in wall-clock time so `simctl recordVideo`
/// captures smooth native & Flutter animations.
Future<void> waitReal(WidgetTester tester, Duration duration) async {
  final sw = Stopwatch()..start();
  while (sw.elapsed < duration) {
    await tester.pump(const Duration(milliseconds: 16));
    await Future<void>.delayed(const Duration(milliseconds: 16));
  }
}

/// Smooth real-time drag on the first visible Scrollable.
Future<void> smoothScroll(
  WidgetTester tester,
  Offset delta, {
  Duration duration = const Duration(milliseconds: 950),
  Duration settlePause = const Duration(milliseconds: 550),
}) async {
  final scrollables = find.byType(Scrollable);
  if (scrollables.evaluate().isEmpty) return;
  await tester.timedDrag(scrollables.first, delta, duration);
  await waitReal(tester, settlePause);
}

/// Opens a modal sheet through the root navigator while hiding native iOS 26 tab bar.
Future<void> openSheet(
  WidgetTester tester,
  ProviderContainer container,
  Widget child,
) async {
  final navContext = tester.element(find.byType(Navigator).first);
  container.read(modalSheetCountProvider.notifier).pushSheet();
  showModalBottomSheet<void>(
    context: navContext,
    isScrollControlled: true,
    useRootNavigator: true,
    backgroundColor: Colors.transparent,
    barrierColor: navContext.colors.scrim,
    shape: const RoundedRectangleBorder(borderRadius: AppSpacing.brSheet),
    builder: (_) => child,
  ).whenComplete(() {
    container.read(modalSheetCountProvider.notifier).popSheet();
  });
  await waitReal(tester, const Duration(milliseconds: 900));
}

Future<void> closeTopSheetIfAny(WidgetTester tester) async {
  final navState = tester.state<NavigatorState>(find.byType(Navigator).first);
  if (navState.canPop()) {
    navState.pop();
    await waitReal(tester, const Duration(milliseconds: 650));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Capture Zetrax launch screenshots & feature videos', (
    WidgetTester tester,
  ) async {
    final bridge = _CaptureBridge();

    final demoDb = ZetraxDatabase.forTesting(
      NativeDatabase.memory(),
      seedDemoOnCreate: true,
    );
    addTearDown(demoDb.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(demoDb),
          enableBootSplashProvider.overrideWithValue(true),
          initializeSupabaseInSplashProvider.overrideWithValue(false),
          isGuestModeProvider.overrideWithValue(false),
          zetraxAiServiceProvider.overrideWithValue(_ShowcaseAiService()),
        ],
        child: const ZetraxApp(),
      ),
    );

    final container = ProviderScope.containerOf(
      tester.element(find.byType(ZetraxApp)),
    );
    final router = container.read(appRouterProvider);
    final repo = container.read(financeRepositoryProvider);

    // Ensure Light Mode + Emerald palette at start
    await bridge.setAppearance('light');
    await repo.updateUserPreferences(themeMode: 'light', localeCode: 'id');
    await container.read(appColorPaletteIdProvider.notifier).selectPalette('emerald');

    try {
      // =======================================================================
      // SCENE 1: Splash Screen & 3-Slide Onboarding
      // =======================================================================
      await bridge.startVideo('01_splash_onboarding');
      await waitReal(tester, const Duration(milliseconds: 700));
      await bridge.screenshot('01_splash_light');
      await waitReal(tester, const Duration(milliseconds: 900));

      router.go('/onboarding');
      await waitReal(tester, const Duration(milliseconds: 900));
      await bridge.screenshot('02_onboarding_slide1');

      // Swipe to slide 2
      final pageView = find.byType(PageView);
      if (pageView.evaluate().isNotEmpty) {
        await tester.timedDrag(
          pageView.first,
          const Offset(-320, 0),
          const Duration(milliseconds: 550),
        );
        await waitReal(tester, const Duration(milliseconds: 900));
        await bridge.screenshot('02_onboarding_slide2');

        // Swipe to slide 3
        await tester.timedDrag(
          pageView.first,
          const Offset(-320, 0),
          const Duration(milliseconds: 550),
        );
        await waitReal(tester, const Duration(milliseconds: 900));
        await bridge.screenshot('02_onboarding_slide3');
      }

      // Transition into Home
      router.go('/home');
      await waitReal(tester, const Duration(milliseconds: 1200));
      await bridge.stopVideo();

      // Quick Dark Splash screenshot
      await repo.updateUserPreferences(themeMode: 'dark');
      await bridge.setAppearance('dark');
      router.go('/splash');
      await waitReal(tester, const Duration(milliseconds: 800));
      await bridge.screenshot('01_splash_dark');

      // Restore Light Mode & Home
      await repo.updateUserPreferences(themeMode: 'light');
      await bridge.setAppearance('light');
      router.go('/home');
      await waitReal(tester, const Duration(milliseconds: 1100));

      // =======================================================================
      // SCENE 2: Dashboard Overview (Light + Hero Dark screenshots)
      // =======================================================================
      await bridge.screenshot('03_home_dashboard_top_light');

      await bridge.startVideo('02_dashboard_overview');
      await waitReal(tester, const Duration(milliseconds: 900));

      // Toggle hide/show balance
      container.read(balanceMaskOverrideProvider.notifier).toggle(false);
      await waitReal(tester, const Duration(milliseconds: 900));
      container.read(balanceMaskOverrideProvider.notifier).toggle(true);
      await waitReal(tester, const Duration(milliseconds: 900));

      // Switch Minggu -> Bulan
      container.read(summaryPeriodProvider.notifier).select(SummaryPeriod.week);
      await waitReal(tester, const Duration(milliseconds: 1000));
      container.read(summaryPeriodProvider.notifier).select(SummaryPeriod.month);
      await waitReal(tester, const Duration(milliseconds: 1000));

      // Scroll smoothly down through charts & cards
      await smoothScroll(tester, const Offset(0, -360));
      await bridge.screenshot('04_home_dashboard_charts_light');
      await smoothScroll(tester, const Offset(0, -420));
      await smoothScroll(tester, const Offset(0, -320));
      // Scroll back to top
      await smoothScroll(tester, const Offset(0, 620), duration: const Duration(milliseconds: 750));
      await smoothScroll(tester, const Offset(0, 620), duration: const Duration(milliseconds: 750));
      await waitReal(tester, const Duration(milliseconds: 600));
      await bridge.stopVideo();

      // Capture Dark Mode Dashboard hero screenshots
      await repo.updateUserPreferences(themeMode: 'dark');
      await bridge.setAppearance('dark');
      await waitReal(tester, const Duration(milliseconds: 800));
      await bridge.screenshot('03_home_dashboard_top_dark');
      await smoothScroll(tester, const Offset(0, -380), settlePause: const Duration(milliseconds: 500));
      await bridge.screenshot('04_home_dashboard_charts_dark');
      await smoothScroll(tester, const Offset(0, 450), settlePause: const Duration(milliseconds: 400));

      // Restore Light Mode
      await repo.updateUserPreferences(themeMode: 'light');
      await bridge.setAppearance('light');
      await waitReal(tester, const Duration(milliseconds: 700));

      // =======================================================================
      // SCENE 3: Quick Add Transaction (Sheet + Keypad + Save)
      // =======================================================================
      await bridge.startVideo('03_quick_add_transaction');
      await waitReal(tester, const Duration(milliseconds: 600));

      await openSheet(
        tester,
        container,
        const TransactionFormSheet(initialType: 'expense'),
      );

      // Tap keypad digits or fill TextField smoothly
      final textFields = find.byType(TextField);
      if (textFields.evaluate().isNotEmpty) {
        await tester.tap(textFields.first);
        await waitReal(tester, const Duration(milliseconds: 400));
        await tester.enterText(textFields.first, '45000');
        await waitReal(tester, const Duration(milliseconds: 700));
      }

      // Tap food category if visible
      final foodChip = find.text('Makan & minum');
      if (foodChip.evaluate().isNotEmpty) {
        await tester.tap(foodChip.first);
        await waitReal(tester, const Duration(milliseconds: 600));
      }

      await bridge.screenshot('06_add_transaction_sheet');
      await waitReal(tester, const Duration(milliseconds: 600));

      // Tap Simpan button
      final saveBtn = find.text('Simpan');
      if (saveBtn.evaluate().isNotEmpty) {
        await tester.tap(saveBtn.last);
        await waitReal(tester, const Duration(milliseconds: 1400));
      } else {
        await closeTopSheetIfAny(tester);
      }
      await bridge.stopVideo();

      // =======================================================================
      // SCENE 4: Transactions List, Detail & Voice Smart Capture
      // =======================================================================
      router.go('/transactions');
      await waitReal(tester, const Duration(milliseconds: 1000));
      await bridge.screenshot('05_transactions_list');

      await bridge.startVideo('04_transactions_swipe_detail');
      await waitReal(tester, const Duration(milliseconds: 800));
      await smoothScroll(tester, const Offset(0, -320));
      await smoothScroll(tester, const Offset(0, 320));

      // Open Smart Capture (Voice) sheet
      await openSheet(
        tester,
        container,
        const SmartCapturePreviewSheet(isVoice: true),
      );
      await waitReal(tester, const Duration(milliseconds: 900));
      await bridge.screenshot('07_smart_capture_voice');
      await waitReal(tester, const Duration(milliseconds: 900));
      await closeTopSheetIfAny(tester);
      await waitReal(tester, const Duration(milliseconds: 500));
      await bridge.stopVideo();

      // =======================================================================
      // SCENE 5: Budgets, Saving Goals & Installments
      // =======================================================================
      router.go('/budgets');
      await waitReal(tester, const Duration(milliseconds: 1000));
      await bridge.screenshot('08_budgets_and_goals');

      await bridge.startVideo('05_budgets_goals_installments');
      await waitReal(tester, const Duration(milliseconds: 900));
      await smoothScroll(tester, const Offset(0, -380));
      await smoothScroll(tester, const Offset(0, -420));
      await smoothScroll(tester, const Offset(0, 500));
      await smoothScroll(tester, const Offset(0, 400));
      await waitReal(tester, const Duration(milliseconds: 600));
      await bridge.stopVideo();

      // =======================================================================
      // SCENE 6: Multi-Wallets & Transfer Sheet
      // =======================================================================
      router.go('/wallets');
      await waitReal(tester, const Duration(milliseconds: 1000));
      await bridge.screenshot('09_wallets_carousel');

      await bridge.startVideo('06_multi_wallets');
      await waitReal(tester, const Duration(milliseconds: 900));
      await smoothScroll(tester, const Offset(0, -300));
      await smoothScroll(tester, const Offset(0, 300));

      // Show Transfer sheet
      await openSheet(
        tester,
        container,
        const TransactionFormSheet(initialType: 'transfer'),
      );
      await waitReal(tester, const Duration(milliseconds: 1100));
      await closeTopSheetIfAny(tester);
      await waitReal(tester, const Duration(milliseconds: 500));
      await bridge.stopVideo();

      // =======================================================================
      // SCENE 7: AI Financial Assistant Chat
      // =======================================================================
      router.push('/ai-assistant');
      await waitReal(tester, const Duration(milliseconds: 1000));

      await bridge.startVideo('07_ai_assistant_chat');
      await waitReal(tester, const Duration(milliseconds: 800));

      final promptChip = find.text('Analisis arus kas & beri 3 saran hemat praktis');
      if (promptChip.evaluate().isNotEmpty) {
        await tester.tap(promptChip.first);
        await waitReal(tester, const Duration(milliseconds: 2200));
      }
      await bridge.screenshot('10_ai_assistant_chat');
      await waitReal(tester, const Duration(milliseconds: 1200));
      await bridge.stopVideo();

      if (router.canPop()) {
        router.pop();
        await waitReal(tester, const Duration(milliseconds: 600));
      }

      // =======================================================================
      // SCENE 8: Reports, Currency Converter & Live Theme/Palette Switch
      // =======================================================================
      await bridge.startVideo('08_reports_currency_appearance');

      // Export Reports
      router.push('/reports');
      await waitReal(tester, const Duration(milliseconds: 1100));
      await bridge.screenshot('12_export_reports');
      await smoothScroll(tester, const Offset(0, -240), duration: const Duration(milliseconds: 700));
      if (router.canPop()) {
        router.pop();
        await waitReal(tester, const Duration(milliseconds: 500));
      }

      // Currency Converter
      router.push('/currency-converter');
      await waitReal(tester, const Duration(milliseconds: 1100));
      await bridge.screenshot('11_currency_converter');
      await smoothScroll(tester, const Offset(0, -240), duration: const Duration(milliseconds: 700));
      if (router.canPop()) {
        router.pop();
        await waitReal(tester, const Duration(milliseconds: 500));
      }

      // Appearance: Dark Mode + Live Color Palette Showcase
      router.push('/settings/appearance');
      await waitReal(tester, const Duration(milliseconds: 900));

      await repo.updateUserPreferences(themeMode: 'dark');
      await bridge.setAppearance('dark');
      await waitReal(tester, const Duration(milliseconds: 1000));

      for (final paletteId in ['ocean', 'violet', 'rose', 'emerald']) {
        await container.read(appColorPaletteIdProvider.notifier).selectPalette(paletteId);
        await waitReal(tester, const Duration(milliseconds: 850));
      }

      await bridge.screenshot('13_appearance_palettes_dark');
      await waitReal(tester, const Duration(milliseconds: 700));
      await bridge.stopVideo();

      // Restore defaults cleanly
      await repo.updateUserPreferences(themeMode: 'light');
      await bridge.setAppearance('light');
      await waitReal(tester, const Duration(milliseconds: 400));
    } finally {
      await bridge.stopVideo();
    }
  });
}
