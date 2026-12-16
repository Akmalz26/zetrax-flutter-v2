import 'package:drift/drift.dart';

import 'app_database.dart';

/// Seeds built-in categories, default user preferences, and realistic initial
/// financial records mirroring the Zetrax-UIUX Figma reference screens.
abstract final class SeedData {
  static Future<void> seedBuiltInCategories(ZetraxDatabase db) async {
    final categories = <CategoriesCompanion>[
      // Expense categories
      CategoriesCompanion.insert(
        id: 'cat_food',
        name: 'Makan & minum',
        type: 'expense',
        iconSymbol: 'fork.knife',
        colorValue: 0xFF136F46,
        sortOrder: const Value(1),
      ),
      CategoriesCompanion.insert(
        id: 'cat_shopping',
        name: 'Belanja',
        type: 'expense',
        iconSymbol: 'cart',
        colorValue: 0xFF84A93C,
        sortOrder: const Value(2),
      ),
      CategoriesCompanion.insert(
        id: 'cat_transport',
        name: 'Transportasi',
        type: 'expense',
        iconSymbol: 'car.fill',
        colorValue: 0xFFC77931,
        sortOrder: const Value(3),
      ),
      CategoriesCompanion.insert(
        id: 'cat_entertainment',
        name: 'Hiburan',
        type: 'expense',
        iconSymbol: 'music.note',
        colorValue: 0xFF6366F1,
        sortOrder: const Value(4),
      ),
      CategoriesCompanion.insert(
        id: 'cat_bills',
        name: 'Tagihan',
        type: 'expense',
        iconSymbol: 'bolt.fill',
        colorValue: 0xFFEAB308,
        sortOrder: const Value(5),
      ),
      CategoriesCompanion.insert(
        id: 'cat_health',
        name: 'Kesehatan',
        type: 'expense',
        iconSymbol: 'heart.fill',
        colorValue: 0xFFEF4444,
        sortOrder: const Value(6),
      ),
      CategoriesCompanion.insert(
        id: 'cat_education',
        name: 'Pendidikan',
        type: 'expense',
        iconSymbol: 'book.fill',
        colorValue: 0xFF0EA5E9,
        sortOrder: const Value(7),
      ),
      CategoriesCompanion.insert(
        id: 'cat_other_exp',
        name: 'Lainnya',
        type: 'expense',
        iconSymbol: 'plus.circle.fill',
        colorValue: 0xFF597267,
        sortOrder: const Value(8),
      ),

      // Income categories
      CategoriesCompanion.insert(
        id: 'cat_salary',
        name: 'Gaji',
        type: 'income',
        iconSymbol: 'banknote.fill',
        colorValue: 0xFF136F46,
        sortOrder: const Value(1),
      ),
      CategoriesCompanion.insert(
        id: 'cat_freelance',
        name: 'Freelance',
        type: 'income',
        iconSymbol: 'folder',
        colorValue: 0xFF0D9488,
        sortOrder: const Value(2),
      ),
      CategoriesCompanion.insert(
        id: 'cat_gift',
        name: 'Hadiah',
        type: 'income',
        iconSymbol: 'gift.fill',
        colorValue: 0xFFD97706,
        sortOrder: const Value(3),
      ),
      CategoriesCompanion.insert(
        id: 'cat_other_inc',
        name: 'Lainnya',
        type: 'income',
        iconSymbol: 'plus.circle.fill',
        colorValue: 0xFF597267,
        sortOrder: const Value(4),
      ),
    ];

    await db.batch((b) {
      b.insertAllOnConflictUpdate(db.categories, categories);
      b.insert(
        db.userPreferences,
        UserPreferencesCompanion.insert(
          id: const Value(1),
          displayName: const Value('Al'),
          username: const Value('al_zetrax'),
        ),
        mode: InsertMode.insertOrIgnore,
      );
    });
  }

  /// Populates realistic demo wallets, transactions, budgets, saving goals,
  /// installments, and notifications matching the Figma screens.
  static Future<void> seedDemoRecords(ZetraxDatabase db) async {
    await seedBuiltInCategories(db);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    // Wallets totaling Rp 1.250.000 after transactions:
    // Initial sum = 0 + 0 + 0 + 0, or realistic starting balances so total = Rp 1.250.000
    // Let's make current balances sum to Rp 1.250.000 right out of the box!
    // Transactions below have:
    // Income: +3.500.000 (BCA) + 750.000 (Jago) = +4.250.000
    // Expense: -35.000 (BCA) - 28.000 (GoPay) - 100.000 (GoPay) - 287.000 (BCA) - 55.000 (Jago) - 495.000 (BCA) - 1.250.000 (BCA Kos/Tagihan) - 750.000 (BCA Belanja) = -3.000.000
    // Net = +1.250.000! Let's make monthly Income = 3.500.000 + ... or match Figma numbers closely!
    // Look at Figma:
    // Total saldo: Rp 1.250.000
    // Pemasukan: Rp 3.500.000 | Pengeluaran: Rp 2.250.000 (Net = 1.250.000!)
    // Look how exact `3.500.000 - 2.250.000 = 1.250.000` is!
    // Let's craft the exact transactions so:
    // - Total Income this month = Rp 3.500.000
    // - Total Expense this month = Rp 2.250.000:
    //   * Makan & minum (45% = 1.012.500 -> e.g. 35.000 + 28.000 + 949.500)
    //   * Belanja (25% = 562.500 -> e.g. 287.000 + 275.500)
    //   * Transportasi (18% = 405.000 -> e.g. 100.000 + 305.000)
    //   * Lainnya / Hiburan (12% = 270.000 -> e.g. 55.000 + 215.000)
    //   Sum of expenses = 1.012.500 + 562.500 + 405.000 + 270.000 = 2.250.000!!
    //   And Total Saldo across wallets = Rp 1.250.000!!

    final wallets = <WalletsCompanion>[
      WalletsCompanion.insert(
        id: 'wallet_bca',
        name: 'BCA utama',
        type: 'bank',
        iconSymbol: const Value('building.columns'),
        colorValue: const Value(0xFF136F46),
        initialBalance: const Value(0),
        currentBalance: const Value(720000),
        isDefault: const Value(true),
        sortOrder: const Value(1),
      ),
      WalletsCompanion.insert(
        id: 'wallet_gopay',
        name: 'GoPay',
        type: 'ewallet',
        iconSymbol: const Value('iphone'),
        colorValue: const Value(0xFF0EA5E9),
        initialBalance: const Value(200000),
        currentBalance: const Value(182000),
        sortOrder: const Value(2),
      ),
      WalletsCompanion.insert(
        id: 'wallet_cash',
        name: 'Tunai',
        type: 'cash',
        iconSymbol: const Value('banknote.fill'),
        colorValue: const Value(0xFFC77931),
        initialBalance: const Value(150000),
        currentBalance: const Value(148000),
        sortOrder: const Value(3),
      ),
      WalletsCompanion.insert(
        id: 'wallet_jago',
        name: 'Bank Jago',
        type: 'bank',
        iconSymbol: const Value('wallet.pass'),
        colorValue: const Value(0xFF7C3AED),
        initialBalance: const Value(-150000),
        currentBalance: const Value(200000),
        sortOrder: const Value(4),
      ),
    ];

    // Ensure dates stay inside the current month when possible, or recent days
    DateTime safeDaysAgo(int daysAgo, int hour, int minute) {
      final candidate = today.subtract(Duration(days: daysAgo));
      if (candidate.month == today.month) {
        return DateTime(
          candidate.year,
          candidate.month,
          candidate.day,
          hour,
          minute,
        );
      }
      // If early in the month (e.g. Dec 2), keep monthly totals accurate on day 1
      return DateTime(today.year, today.month, 1, hour, minute);
    }

    final transactions = <TransactionsCompanion>[
      TransactionsCompanion.insert(
        id: 'tx_1',
        type: 'expense',
        amount: 35000,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_food'),
        title: 'Makan siang',
        note: const Value('Nasi ayam di kantor'),
        occurredAt: DateTime(today.year, today.month, today.day, 12, 30),
      ),
      TransactionsCompanion.insert(
        id: 'tx_2',
        type: 'income',
        amount: 2750000,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_salary'),
        title: 'Gaji bulanan',
        note: const Value('Gaji pokok'),
        occurredAt: DateTime(today.year, today.month, today.day, 9, 0),
      ),
      TransactionsCompanion.insert(
        id: 'tx_3',
        type: 'expense',
        amount: 28000,
        walletId: 'wallet_gopay',
        categoryId: const Value('cat_food'),
        title: 'Kopi sore',
        note: const Value('Es kopi susu oat'),
        occurredAt: safeDaysAgo(1, 16, 20),
      ),
      TransactionsCompanion.insert(
        id: 'tx_4',
        type: 'expense',
        amount: 100000,
        walletId: 'wallet_gopay',
        categoryId: const Value('cat_transport'),
        title: 'Bensin',
        note: const Value('Pertamax full tank'),
        occurredAt: safeDaysAgo(1, 8, 15),
      ),
      TransactionsCompanion.insert(
        id: 'tx_5',
        type: 'expense',
        amount: 287000,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_shopping'),
        title: 'Belanja mingguan',
        note: const Value('Kebutuhan dapur & buah'),
        occurredAt: safeDaysAgo(2, 18, 10),
      ),
      TransactionsCompanion.insert(
        id: 'tx_6',
        type: 'expense',
        amount: 55000,
        walletId: 'wallet_jago',
        categoryId: const Value('cat_entertainment'),
        title: 'Langganan musik',
        note: const Value('Paket individu bulanan'),
        occurredAt: safeDaysAgo(2, 7, 0),
      ),
      TransactionsCompanion.insert(
        id: 'tx_7',
        type: 'income',
        amount: 750000,
        walletId: 'wallet_jago',
        categoryId: const Value('cat_freelance'),
        title: 'Freelance desain',
        note: const Value('Revisi UI landing page'),
        occurredAt: safeDaysAgo(2, 6, 30),
      ),
      TransactionsCompanion.insert(
        id: 'tx_8',
        type: 'expense',
        amount: 949500,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_food'),
        title: 'Katering sehat bulanan',
        note: const Value('Paket makan siang 20 hari'),
        occurredAt: safeDaysAgo(3, 11, 0),
      ),
      TransactionsCompanion.insert(
        id: 'tx_9',
        type: 'expense',
        amount: 275500,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_shopping'),
        title: 'Perlengkapan kerja',
        note: const Value('Stand laptop & kabel USB-C'),
        occurredAt: safeDaysAgo(4, 19, 45),
      ),
      TransactionsCompanion.insert(
        id: 'tx_10',
        type: 'expense',
        amount: 305000,
        walletId: 'wallet_cash',
        categoryId: const Value('cat_transport'),
        title: 'Kartu MRT & KRL',
        note: const Value('Isi ulang saldo komuter'),
        occurredAt: safeDaysAgo(5, 8, 0),
      ),
      TransactionsCompanion.insert(
        id: 'tx_11',
        type: 'expense',
        amount: 215000,
        walletId: 'wallet_bca',
        categoryId: const Value('cat_bills'),
        title: 'Paket internet & listrik',
        note: const Value('Token listrik & kuota data'),
        occurredAt: safeDaysAgo(6, 14, 15),
      ),
    ];

    final budgets = <BudgetsCompanion>[
      BudgetsCompanion.insert(
        id: 'budget_food',
        categoryId: 'cat_food',
        limitAmount: 1200000,
      ),
      BudgetsCompanion.insert(
        id: 'budget_shopping',
        categoryId: 'cat_shopping',
        limitAmount: 750000,
      ),
      BudgetsCompanion.insert(
        id: 'budget_transport',
        categoryId: 'cat_transport',
        limitAmount: 500000,
      ),
      BudgetsCompanion.insert(
        id: 'budget_entertainment',
        categoryId: 'cat_entertainment',
        limitAmount: 300000,
      ),
    ];

    final goals = <SavingGoalsCompanion>[
      SavingGoalsCompanion.insert(
        id: 'goal_emergency',
        name: 'Dana darurat',
        targetAmount: 5000000,
        currentAmount: const Value(3100000),
        deadline: Value(DateTime(now.year + 1, 3, 31)),
        iconSymbol: const Value('shield.fill'),
        colorValue: const Value(0xFF136F46),
        sourceWalletId: const Value('wallet_bca'),
      ),
      SavingGoalsCompanion.insert(
        id: 'goal_vacation',
        name: 'Liburan Bali',
        targetAmount: 4000000,
        currentAmount: const Value(1600000),
        deadline: Value(DateTime(now.year + 1, 6, 15)),
        iconSymbol: const Value('gift.fill'),
        colorValue: const Value(0xFF0D9488),
        sourceWalletId: const Value('wallet_jago'),
      ),
    ];

    final installments = <InstallmentsCompanion>[
      InstallmentsCompanion.insert(
        id: 'inst_laptop',
        name: 'Laptop',
        totalAmount: 5400000,
        totalTenor: 12,
        paidTenor: const Value(3),
        monthlyAmount: 450000,
        dueDay: const Value(5),
        walletId: const Value('wallet_bca'),
        status: const Value('due'),
      ),
      InstallmentsCompanion.insert(
        id: 'inst_phone',
        name: 'Cicilan HP',
        totalAmount: 3600000,
        totalTenor: 6,
        paidTenor: const Value(4),
        monthlyAmount: 600000,
        dueDay: const Value(18),
        walletId: const Value('wallet_jago'),
        status: const Value('active'),
      ),
    ];

    final notifications = <AppNotificationsCompanion>[
      AppNotificationsCompanion.insert(
        id: 'notif_1',
        title: 'Cicilan Laptop segera jatuh tempo',
        body: 'Tagihan ke-4 sebesar Rp 450.000 jatuh tempo tanggal 5 bulan ini.',
        type: const Value('installment'),
        isRead: const Value(false),
        createdAt: Value(now.subtract(const Duration(hours: 2))),
      ),
      AppNotificationsCompanion.insert(
        id: 'notif_2',
        title: 'Anggaran Makan & minum mencapai 84%',
        body: 'Kamu telah memakai Rp 1.012.500 dari batas Rp 1.200.000.',
        type: const Value('budget'),
        isRead: const Value(false),
        createdAt: Value(now.subtract(const Duration(hours: 6))),
      ),
      AppNotificationsCompanion.insert(
        id: 'notif_3',
        title: 'Milestone Target Tabungan 62%!',
        body: 'Dana darurat sudah terkumpul Rp 3.100.000 dari Rp 5.000.000.',
        type: const Value('goal'),
        isRead: const Value(true),
        createdAt: Value(now.subtract(const Duration(days: 1))),
      ),
    ];

    await db.batch((b) {
      b.insertAllOnConflictUpdate(db.wallets, wallets);
      b.insertAllOnConflictUpdate(db.transactions, transactions);
      b.insertAllOnConflictUpdate(db.budgets, budgets);
      b.insertAllOnConflictUpdate(db.savingGoals, goals);
      b.insertAllOnConflictUpdate(db.installments, installments);
      b.insertAllOnConflictUpdate(db.appNotifications, notifications);
    });
  }
}
