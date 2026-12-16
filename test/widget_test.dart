import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

void main() {
  testWidgets(
    'Zetrax app renders Beranda, toggles balance mask, and navigates all 4 tabs',
    (WidgetTester tester) async {
      final semanticsHandle = tester.ensureSemantics();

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
          overrides: [
            zetraxDatabaseProvider.overrideWithValue(testDb),
          ],
          child: const ZetraxApp(),
        ),
      );

      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      // Verify Beranda hero & seeded metrics matching Figma
      expect(find.text('Halo, Al'), findsOneWidget);
      expect(find.text('Total saldo'), findsOneWidget);
      expect(find.text('Rp 1.250.000'), findsOneWidget);
      expect(find.text('Pemasukan'), findsOneWidget);
      expect(find.text('Pengeluaran'), findsOneWidget);

      // Toggle hide balance via eye button semantics
      final hideBtn = find.bySemanticsLabel('Sembunyikan saldo');
      expect(hideBtn, findsOneWidget);
      await tester.tap(hideBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('Rp \u2022\u2022\u2022\u2022\u2022\u2022\u2022\u2022'),
        findsWidgets,
      );

      // Switch to Transaksi tab
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      expect(find.text('Cari transaksi'), findsOneWidget);
      expect(find.text('Makan siang'), findsOneWidget);

      // Switch to Anggaran tab
      await tester.tap(find.text('Anggaran').last);
      await tester.pumpAndSettle();
      expect(find.text('Batas pengeluaran bulanan'), findsOneWidget);

      // Switch to Dompet tab
      await tester.tap(find.text('Dompet').last);
      await tester.pumpAndSettle();
      expect(find.text('BCA utama'), findsOneWidget);

      semanticsHandle.dispose();
      // Unmount widget tree and flush Drift's zero-duration stream cleanup timer
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets(
    'Empty transactions state opens Add Transaction keypad and saves new record',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1179, 2556);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final testDb = ZetraxDatabase.forTesting(
        NativeDatabase.memory(),
        seedDemoOnCreate: false,
      );

      final container = ProviderContainer(
        overrides: [zetraxDatabaseProvider.overrideWithValue(testDb)],
      );

      await container.read(financeRepositoryProvider).createWallet(
            name: 'BCA utama',
            type: 'bank',
            iconSymbol: 'building.columns',
            colorValue: 0xFF136F46,
            initialBalance: 500000,
            isDefault: true,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // Navigate to Transaksi tab -> verify Figma Empty State (`15 · Transaksi kosong`)
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      expect(find.text('Mulai cerita keuanganmu'), findsOneWidget);

      // Tap 'Tambah transaksi' button on Empty State
      await tester.tap(find.text('Tambah transaksi'));
      await tester.pumpAndSettle();

      // Enter 45000 via native device keyboard input field
      await tester.enterText(
        find.byKey(const ValueKey('tx_amount_input')),
        '45000',
      );
      await tester.pumpAndSettle();

      expect(find.text('Rp 45.000'), findsOneWidget);

      // Tap Simpan (wait 9s so AdaptiveSnackBar auto-dismiss timer completes cleanly)
      await tester.tap(find.text('Simpan'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(find.text('1 transaksi'), findsOneWidget);
      expect(find.text('\u2212Rp 45.000'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );
}
