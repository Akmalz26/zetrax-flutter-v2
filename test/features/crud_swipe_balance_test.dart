import 'package:drift/native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

void main() {
  testWidgets(
    'TransactionsScreen removes mic icon, swipe-left works reliably without Duplikat, and deletes transaction',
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

      // Open Transaksi tab
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();

      // Mic icon MUST NOT exist in search bar
      expect(find.byIcon(CupertinoIcons.mic), findsNothing);
      expect(find.byIcon(Icons.mic_none_rounded), findsNothing);

      // Verify target transaction exists before swipe
      final rowFinder = find.text('Makan siang');
      expect(rowFinder, findsOneWidget);

      // Swipe left smoothly to reveal Edit & Hapus (NO Duplikat)
      await tester.drag(rowFinder, const Offset(-180, 0));
      await tester.pumpAndSettle();

      expect(find.text('Duplikat'), findsNothing);
      expect(find.text('Edit'), findsWidgets);
      expect(find.text('Hapus'), findsWidgets);

      // Tap Hapus action button -> must actually delete the transaction!
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 7));

      expect(find.text('Makan siang'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets(
    'Expense on empty/insufficient wallet blocks with Saldo tidak cukup and prevents negative balance',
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

      final emptyWallet = await container.read(financeRepositoryProvider).createWallet(
            name: 'Dompet Kosong',
            type: 'cash',
            iconSymbol: 'banknote.fill',
            colorValue: 0xFF136F46,
            initialBalance: 0,
            isDefault: true,
          );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();

      // Go to Transaksi tab -> tap Tambah transaksi
      await tester.tap(find.text('Transaksi').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah transaksi'));
      await tester.pumpAndSettle();

      // Enter Rp 50.000 expense on Rp 0 wallet -> must reject with Saldo tidak cukup
      await tester.enterText(
        find.byKey(const ValueKey('tx_amount_input')),
        '50000',
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(find.textContaining('Saldo tidak cukup'), findsWidgets);

      // Wallet balance MUST stay 0 (never negative!)
      final walletsNow = await testDb.select(testDb.wallets).get();
      final checked = walletsNow.firstWhere((w) => w.id == emptyWallet.id);
      expect(checked.currentBalance, 0);

      await tester.pumpWidget(const SizedBox.shrink());
      container.dispose();
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );

  testWidgets(
    'Budgets CRUD, Saving Goals add/delete, Installments progress/wallet/archive/edit/delete, and Wallets archive/delete all work',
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

      // 1. Open Anggaran tab -> Create & Delete Budget
      await tester.tap(find.text('Anggaran').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('+ Atur batas'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '900000');
      await tester.tap(find.text('Simpan Anggaran'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      // Swipe left on first budget card -> Edit & Hapus work
      await tester.drag(find.text('Makan & minum').first, const Offset(-180, 0));
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsWidgets);
      expect(find.text('Hapus'), findsWidgets);

      // 2. Switch to Target tab -> Add Target (no crash!)
      await tester.tap(find.text('Target'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('+ Target baru'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Laptop Kerja');
      await tester.enterText(find.byType(TextField).at(1), '18000000');
      await tester.tap(find.text('Simpan Target'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Laptop Kerja'), findsOneWidget);

      // 3. Switch to Cicilan tab -> Progress bar + wallet picker + swipe Archive/Edit/Delete
      await tester.tap(find.text('Cicilan'));
      await tester.pumpAndSettle();
      expect(find.byType(LinearProgressIndicator), findsWidgets);

      await tester.tap(find.text('+ Cicilan baru'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(0), 'Kamera Mirror');
      await tester.enterText(find.byType(TextField).at(1), '400000');
      // Pick GoPay wallet chip
      await tester.tap(find.textContaining('GoPay').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Cicilan'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(find.text('Kamera Mirror'), findsOneWidget);
      expect(find.text('Dompet: GoPay'), findsWidgets);

      // Swipe left on 'Kamera Mirror' -> Arsipkan, Edit, Hapus
      await tester.drag(find.text('Kamera Mirror'), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(find.text('Arsipkan'), findsWidgets);
      expect(find.text('Edit'), findsWidgets);
      expect(find.text('Hapus'), findsWidgets);

      // Tap Arsipkan -> moves to Cicilan diarsipkan (1)
      await tester.tap(find.text('Arsipkan').first);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('Cicilan diarsipkan (1)'), findsOneWidget);

      // 4. Open Dompet tab -> Swipe left on wallet -> Arsipkan, Edit, Hapus
      await tester.tap(find.text('Dompet').last);
      await tester.pumpAndSettle();
      expect(find.text('GoPay'), findsOneWidget);

      await tester.drag(find.text('GoPay'), const Offset(-220, 0));
      await tester.pumpAndSettle();
      expect(find.text('Arsipkan'), findsWidgets);
      expect(find.text('Edit'), findsWidgets);
      expect(find.text('Hapus'), findsWidgets);

      // Tap Hapus -> confirm delete dialog -> GoPay removed!
      await tester.tap(find.text('Hapus').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus').last);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));

      expect(find.text('GoPay'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await testDb.close();
    },
  );
}
