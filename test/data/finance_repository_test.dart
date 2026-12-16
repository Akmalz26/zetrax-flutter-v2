import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zetrax/data/local/app_database.dart';
import 'package:zetrax/data/repositories/finance_repository.dart';

void main() {
  late ZetraxDatabase db;
  late DriftFinanceRepository repo;

  setUp(() {
    db = ZetraxDatabase.forTesting(
      NativeDatabase.memory(),
      seedDemoOnCreate: false,
    );
    repo = DriftFinanceRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'maintains atomic wallet balance across income, expense, transfer, edit, delete, and undo',
    () async {
      final bca = await repo.createWallet(
        name: 'BCA utama',
        type: 'bank',
        iconSymbol: 'building.columns',
        colorValue: 0xFF136F46,
        initialBalance: 1000000,
        isDefault: true,
      );
      final gopay = await repo.createWallet(
        name: 'GoPay',
        type: 'ewallet',
        iconSymbol: 'iphone',
        colorValue: 0xFF0EA5E9,
        initialBalance: 200000,
      );

      // 1. Add income (+500.000 to BCA -> 1.500.000)
      await repo.addTransaction(
        type: 'income',
        amount: 500000,
        walletId: bca.id,
        categoryId: 'cat_salary',
        title: 'Bonus',
        occurredAt: DateTime(2026, 12, 2, 9, 0),
      );

      // 2. Add expense (-150.000 from BCA -> 1.350.000)
      final expId = await repo.addTransaction(
        type: 'expense',
        amount: 150000,
        walletId: bca.id,
        categoryId: 'cat_food',
        title: 'Makan siang tim',
        occurredAt: DateTime(2026, 12, 2, 12, 30),
      );

      // 3. Transfer 300.000 from BCA to GoPay with 2.500 admin fee
      // BCA -> 1.047.500, GoPay -> 500.000
      await repo.addTransaction(
        type: 'transfer',
        amount: 300000,
        adminFee: 2500,
        walletId: bca.id,
        destinationWalletId: gopay.id,
        title: 'Top up GoPay',
        occurredAt: DateTime(2026, 12, 2, 14, 0),
      );

      var wallets = await repo.watchWallets().first;
      var bcaNow = wallets.firstWhere((w) => w.id == bca.id);
      var gopayNow = wallets.firstWhere((w) => w.id == gopay.id);
      expect(bcaNow.currentBalance, 1047500);
      expect(gopayNow.currentBalance, 500000);

      // 4. Edit expense: move from BCA (150.000) to GoPay (200.000)
      // BCA reverts +150.000 -> 1.197.500; GoPay -200.000 -> 300.000
      await repo.updateTransaction(
        id: expId,
        type: 'expense',
        amount: 200000,
        walletId: gopay.id,
        categoryId: 'cat_food',
        title: 'Makan siang tim (revisi)',
        occurredAt: DateTime(2026, 12, 2, 12, 30),
      );

      wallets = await repo.watchWallets().first;
      bcaNow = wallets.firstWhere((w) => w.id == bca.id);
      gopayNow = wallets.firstWhere((w) => w.id == gopay.id);
      expect(bcaNow.currentBalance, 1197500);
      expect(gopayNow.currentBalance, 300000);

      // 5. Delete expense -> GoPay reverts +200.000 -> 500.000
      final backup = await repo.deleteTransaction(expId);
      expect(backup, isNotNull);
      wallets = await repo.watchWallets().first;
      expect(
        wallets.firstWhere((w) => w.id == gopay.id).currentBalance,
        500000,
      );

      // 6. Undo delete -> GoPay deducts 200.000 again -> 300.000
      await repo.restoreTransaction(backup!);
      wallets = await repo.watchWallets().first;
      expect(
        wallets.firstWhere((w) => w.id == gopay.id).currentBalance,
        300000,
      );
    },
  );

  test(
    'handles saving goal milestone notification and installment payoff',
    () async {
      final bca = await repo.createWallet(
        name: 'BCA',
        type: 'bank',
        iconSymbol: 'building.columns',
        colorValue: 0xFF136F46,
        initialBalance: 2000000,
      );

      await repo.createSavingGoal(
        name: 'Dana Darurat Mini',
        targetAmount: 500000,
        sourceWalletId: bca.id,
      );
      final goal = (await repo.watchSavingGoals().first).single;

      await repo.depositToGoal(
        goalId: goal.id,
        amount: 500000,
        walletId: bca.id,
      );

      final updatedGoal = (await repo.watchSavingGoals().first).single;
      expect(updatedGoal.currentAmount, 500000);

      final notifs = await repo.watchNotifications().first;
      expect(notifs.any((n) => n.type == 'goal'), isTrue);

      await repo.createInstallment(
        name: 'Headphone',
        totalAmount: 400000,
        totalTenor: 1,
        monthlyAmount: 400000,
        dueDay: 10,
        walletId: bca.id,
      );
      final inst = (await repo.watchInstallments().first).single;
      await repo.payInstallment(installmentId: inst.id, walletId: bca.id);

      final paidInst = (await repo.watchInstallments().first).single;
      expect(paidInst.paidTenor, 1);
      expect(paidInst.status, 'paidOff');

      final bcaFinal = (await repo.watchWallets().first).single;
      // 2.000.000 - 500.000 (goal) - 400.000 (installment) = 1.100.000
      expect(bcaFinal.currentBalance, 1100000);
    },
  );
}
