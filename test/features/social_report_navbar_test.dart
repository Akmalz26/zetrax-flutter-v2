import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/app/router.dart';
import 'package:zetrax/core/theme/app_color_palettes.dart';
import 'package:zetrax/core/theme/app_colors.dart';
import 'package:zetrax/core/theme/app_theme.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/features/reports/presentation/export_report_screen.dart';
import 'package:zetrax/features/settings/presentation/pin_lock_sheet.dart';
import 'package:zetrax/features/settings/presentation/profile_screen.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

void main() {
  testWidgets(
    'Shell navbar enforces TabBarMinimizeBehavior.never and excludes user chat',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: true,
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      final scaffold = tester.widget<AdaptiveScaffold>(
        find.byType(AdaptiveScaffold),
      );
      expect(scaffold.minimizeBehavior, TabBarMinimizeBehavior.never);
      expect(find.text('Chat Keuangan'), findsNothing);

      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -320),
      );
      await tester.pumpAndSettle();

      final scaffoldAfterScroll = tester.widget<AdaptiveScaffold>(
        find.byType(AdaptiveScaffold),
      );
      expect(scaffoldAfterScroll.minimizeBehavior, TabBarMinimizeBehavior.never);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets(
    'WhatsApp-style SettingsScreen opens Edit Profil and Tampilan (16 solid colors)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: true,
      );
      final container = ProviderContainer(
        overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
      );

      expect(ZetraxPalettes.all.length, 16);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      BuildContext homeCtx = tester.element(find.text('Total saldo'));
      expect(homeCtx.colors.brand, const Color(0xFF136F46));

      // Navigate to SettingsScreen
      container.read(appRouterProvider).push('/settings');
      await tester.pumpAndSettle();

      // Verify new 6-group structure: Umum, Tampilan, Notifikasi, Keamanan, Ekspor Data, Tentang Zetrax
      expect(find.text('WARNA TEMA SOLID'), findsNothing);
      expect(find.text('UMUM'), findsOneWidget);
      expect(find.text('Bahasa'), findsOneWidget);
      expect(find.text('Mata uang'), findsOneWidget);
      expect(find.text('TAMPILAN'), findsOneWidget);
      expect(find.text('Tema aplikasi'), findsOneWidget);
      expect(find.text('Tema warna'), findsOneWidget);

      // Tap centered profile name ('Al') -> opens Edit Profil
      await tester.tap(find.text('Al').first);
      await tester.pumpAndSettle();

      expect(find.text('Edit Profil'), findsWidgets);
      expect(find.text('Nama Lengkap'), findsOneWidget);
      expect(find.text('Status fokus keuangan'), findsNothing);
      expect(find.text('WARNA AVATAR & SAMPUL'), findsNothing);

      // Pop back to SettingsScreen, then tap 'Tema warna' -> opens AppearanceScreen
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tema warna'));
      await tester.pumpAndSettle();

      expect(find.text('MODE LAYAR'), findsOneWidget);
      expect(find.text('WARNA TEMA SOLID'), findsOneWidget);
      expect(find.text('16 Warna'), findsOneWidget);

      // Select solid 'Ungu' (#6D28D9)
      await tester.tap(find.text('Ungu'));
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pumpAndSettle();

      expect(container.read(appColorPaletteIdProvider), 'violet');

      // Pop back to Beranda and verify entire app is recolored solidly to Violet
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      container.read(appRouterProvider).pop();
      await tester.pumpAndSettle();

      homeCtx = tester.element(find.text('Total saldo'));
      expect(homeCtx.colors.brand, const Color(0xFF6D28D9));

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets('ExportReportScreen, ProfileScreen, and PinPadSheet render cleanly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1179, 2556);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final testDb = ZetraxDatabase.forTesting(
      NativeDatabase.memory(),
      seedDemoOnCreate: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
        child: MaterialApp(
          theme: AppTheme.materialLight(paletteId: 'ocean'),
          home: const ExportReportScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('PRATINJAU ISI LAPORAN'), findsOneWidget);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
        child: MaterialApp(
          theme: AppTheme.materialLight(paletteId: 'rose'),
          home: const ProfileScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nama Lengkap'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.materialDark(paletteId: 'amber'),
        home: const Scaffold(
          body: PinPadSheet(isSetupMode: false, expectedPin: '2580'),
        ),
      ),
    );
    await tester.tap(find.text('1'));
    await tester.tap(find.text('2'));
    await tester.tap(find.text('3'));
    await tester.tap(find.text('4'));
    await tester.pump();
    expect(find.text('PIN salah, silakan coba lagi.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(Duration.zero);
    await testDb.close();
  });
}
