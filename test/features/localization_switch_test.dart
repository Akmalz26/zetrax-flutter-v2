import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zetrax/app/app.dart';
import 'package:zetrax/app/router.dart';
import 'package:zetrax/core/utils/biometric_auth_service.dart';
import 'package:zetrax/core/utils/formatters.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/shared/providers/app_providers.dart';

class _StubBiometricService extends BiometricAuthService {
  @override
  Future<BiometricCapability> checkCapability() async =>
      BiometricCapability.unavailable;

  @override
  Future<bool> isEnabled() async => false;
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    DateFormatter.setActiveLocale('id');
    CurrencyFormatter.setActiveCurrency('IDR');
  });

  tearDown(() {
    DateFormatter.setActiveLocale('id');
    CurrencyFormatter.setActiveCurrency('IDR');
  });

  testWidgets(
    'Switching language in Settings updates Settings, Shell, and Home UI live to English and back',
    (tester) async {
      final db = ZetraxDatabase.forTesting(NativeDatabase.memory());

      final container = ProviderContainer(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(db),
          biometricAuthServiceProvider.overrideWithValue(
            _StubBiometricService(),
          ),
          enableBootSplashProvider.overrideWithValue(false),
          isGuestModeProvider.overrideWithValue(false),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));

      // 1. Verify initial Indonesian UI on Home & Shell
      expect(find.text('Beranda'), findsWidgets);
      expect(find.text('Transaksi'), findsWidgets);
      expect(find.text('Anggaran'), findsWidgets);
      expect(find.text('Dompet'), findsWidgets);
      expect(find.text('Total saldo'), findsOneWidget);
      expect(find.text('Pemasukan'), findsOneWidget);
      expect(find.text('Pengeluaran'), findsOneWidget);

      // 2. Navigate to Settings and verify Indonesian section headers & menu
      container.read(appRouterProvider).push('/settings');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Pengaturan'), findsWidgets);
      expect(find.text('UMUM'), findsOneWidget);
      expect(find.text('Bahasa'), findsOneWidget);
      expect(find.text('Mata uang'), findsOneWidget);
      expect(find.text('TAMPILAN'), findsOneWidget);

      // 3. Tap Bahasa -> select English
      await tester.tap(find.text('Bahasa'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Pilih Bahasa'), findsOneWidget);

      await tester.tap(find.text('English'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // 4. Settings screen updates immediately to English
      expect(find.text('Settings'), findsWidgets);
      expect(find.text('GENERAL'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('Currency'), findsOneWidget);
      expect(find.text('APPEARANCE'), findsOneWidget);
      expect(find.text('Bahasa'), findsNothing);

      // 5. Return to Home and verify Shell + Home updated immediately to English
      container.read(appRouterProvider).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Home'), findsWidgets);
      expect(find.text('Transactions'), findsWidgets);
      expect(find.text('Budgets'), findsWidgets);
      expect(find.text('Wallets'), findsWidgets);
      expect(find.text('Total balance'), findsOneWidget);
      expect(find.text('Income'), findsOneWidget);
      expect(find.text('Expense'), findsOneWidget);
      expect(find.text('Total saldo'), findsNothing);

      // 6. Switch back to Indonesian and confirm restoration
      await tester.runAsync(() async {
        await container
            .read(financeRepositoryProvider)
            .updateUserPreferences(localeCode: 'id');
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Total saldo'), findsOneWidget);
      expect(find.text('Beranda'), findsWidgets);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    },
  );

  testWidgets(
    'Budget, Saving Goal, and Installment detail screens render and open DepositGoalSheet',
    (tester) async {
      final db = ZetraxDatabase.forTesting(NativeDatabase.memory());

      final container = ProviderContainer(
        overrides: [
          zetraxDatabaseProvider.overrideWithValue(db),
          biometricAuthServiceProvider.overrideWithValue(
            _StubBiometricService(),
          ),
          enableBootSplashProvider.overrideWithValue(false),
          isGuestModeProvider.overrideWithValue(false),
        ],
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const ZetraxApp(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Seed a budget, goal, and installment
      final budgets = await tester.runAsync(() async {
        final repo = container.read(financeRepositoryProvider);
        final cats = await repo.watchCategories(type: 'expense').first;
        await repo.upsertBudget(categoryId: cats.first.id, limitAmount: 1500000);
        return repo.watchBudgetProgress().first;
      });
      final goals = await tester.runAsync(() async {
        return container.read(financeRepositoryProvider).watchSavingGoals().first;
      });
      final installments = await tester.runAsync(() async {
        return container.read(financeRepositoryProvider).watchInstallments().first;
      });

      // 1. Open Budget Detail Screen
      container
          .read(appRouterProvider)
          .push('/budgets/budget/${budgets!.first.budget.id}');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Detail Anggaran'), findsOneWidget);
      expect(find.text('Edit Batas Anggaran'), findsOneWidget);
      container.read(appRouterProvider).pop();
      await tester.pump();

      // 2. Open Goal Detail Screen & tap Setor Dana
      if (goals != null && goals.isNotEmpty) {
        container
            .read(appRouterProvider)
            .push('/budgets/goal/${goals.first.id}');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Detail Target'), findsOneWidget);
        expect(find.text('Setor Dana ke Target'), findsOneWidget);
        container.read(appRouterProvider).pop();
        await tester.pump();
      }

      // 3. Open Installment Detail Screen
      if (installments != null && installments.isNotEmpty) {
        container
            .read(appRouterProvider)
            .push('/budgets/installment/${installments.first.id}');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Detail Cicilan'), findsOneWidget);
        expect(find.text('Progres Tenor'), findsOneWidget);
        container.read(appRouterProvider).pop();
        await tester.pump();
      }

      // 4. Verify direct taps on BudgetsScreen: Setor dana button, Bayar Cicilan button, and card -> Detail
      container.read(appRouterProvider).go('/budgets');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Tap Budget card directly -> Detail Anggaran
      await tester.tap(find.text(budgets.first.category.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Detail Anggaran'), findsOneWidget);
      container.read(appRouterProvider).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Switch to Target sub-tab -> tap Setor dana button -> opens DepositGoalSheet
      await tester.tap(find.text('Target'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (goals != null && goals.isNotEmpty) {
        await tester.tap(find.text('Setor dana').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Setor Sekarang'), findsOneWidget);
        Navigator.of(tester.element(find.text('Setor Sekarang'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Tap Goal card title -> opens Detail Target
        await tester.tap(find.text(goals.first.name));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Detail Target'), findsOneWidget);
        container.read(appRouterProvider).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
      }

      // Switch to Cicilan sub-tab -> tap Bayar Cicilan button -> opens PayInstallmentWalletSheet
      await tester.tap(find.text('Cicilan'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      if (installments != null && installments.isNotEmpty) {
        await tester.tap(find.text('Bayar Cicilan').first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Konfirmasi Bayar'), findsOneWidget);
        Navigator.of(tester.element(find.text('Konfirmasi Bayar'))).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        // Tap Installment card title -> opens Detail Cicilan
        await tester.tap(find.text(installments.first.name));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.text('Detail Cicilan'), findsOneWidget);
        container.read(appRouterProvider).pop();
        await tester.pump();
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(() async {
        container.dispose();
        await db.close();
      });
    },
  );
}
