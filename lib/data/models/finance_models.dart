import '../../core/l10n/app_l10n.dart';
import '../local/app_database.dart';

enum SummaryPeriod { week, month }

enum QuickTransactionFilter { all, income, expense }

enum FilterPeriodMode { thisMonth, customRange }

class TransactionFilter {
  const TransactionFilter({
    this.searchQuery = '',
    this.quickType = QuickTransactionFilter.all,
    this.periodMode = FilterPeriodMode.thisMonth,
    this.startDate,
    this.endDate,
    this.walletId,
    this.categoryIds = const <String>{},
  });

  final String searchQuery;
  final QuickTransactionFilter quickType;
  final FilterPeriodMode periodMode;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? walletId;
  final Set<String> categoryIds;

  int get activeAdvancedCount {
    var count = 0;
    if (periodMode == FilterPeriodMode.customRange &&
        (startDate != null || endDate != null)) {
      count++;
    }
    if (walletId != null) count++;
    if (categoryIds.isNotEmpty) count++;
    return count;
  }

  bool get hasAnyFilter =>
      searchQuery.trim().isNotEmpty ||
      quickType != QuickTransactionFilter.all ||
      activeAdvancedCount > 0;

  TransactionFilter copyWith({
    String? searchQuery,
    QuickTransactionFilter? quickType,
    FilterPeriodMode? periodMode,
    DateTime? startDate,
    bool clearStartDate = false,
    DateTime? endDate,
    bool clearEndDate = false,
    String? walletId,
    bool clearWalletId = false,
    Set<String>? categoryIds,
  }) {
    return TransactionFilter(
      searchQuery: searchQuery ?? this.searchQuery,
      quickType: quickType ?? this.quickType,
      periodMode: periodMode ?? this.periodMode,
      startDate: clearStartDate ? null : (startDate ?? this.startDate),
      endDate: clearEndDate ? null : (endDate ?? this.endDate),
      walletId: clearWalletId ? null : (walletId ?? this.walletId),
      categoryIds: categoryIds ?? this.categoryIds,
    );
  }
}

class EnrichedTransaction {
  const EnrichedTransaction({
    required this.transaction,
    required this.wallet,
    this.destinationWallet,
    this.category,
  });

  final Transaction transaction;
  final Wallet wallet;
  final Wallet? destinationWallet;
  final Category? category;

  bool get isIncome => transaction.type == 'income';
  bool get isExpense => transaction.type == 'expense';
  bool get isTransfer => transaction.type == 'transfer';

  String get subtitleLabel {
    if (isTransfer) {
      final destName = destinationWallet?.name ??
          AppL10n.tr('Dompet tujuan', 'Destination wallet');
      return '${wallet.name} \u2192 $destName';
    }
    if (category != null) {
      return AppL10n.categoryLabel(category!.name);
    }
    return isIncome
        ? AppL10n.tr('Pemasukan', 'Income')
        : AppL10n.tr('Pengeluaran', 'Expense');
  }
}

class DayTransactionsGroup {
  const DayTransactionsGroup({
    required this.day,
    required this.items,
  });

  final DateTime day;
  final List<EnrichedTransaction> items;

  int get netAmount {
    var net = 0;
    for (final item in items) {
      if (item.isIncome) net += item.transaction.amount;
      if (item.isExpense) net -= item.transaction.amount;
    }
    return net;
  }
}

class TransactionsListViewData {
  const TransactionsListViewData({
    required this.groups,
    required this.totalCount,
    required this.netOrFilteredTotal,
    required this.periodLabel,
  });

  final List<DayTransactionsGroup> groups;
  final int totalCount;
  final int netOrFilteredTotal;
  final String periodLabel;
}

class DailyCashflowPoint {
  const DailyCashflowPoint({
    required this.date,
    required this.cumulativeBalance,
    required this.dayNet,
  });

  final DateTime date;
  final int cumulativeBalance;
  final int dayNet;
}

class CategoryShare {
  const CategoryShare({
    required this.name,
    required this.amount,
    required this.percentage,
    required this.colorValue,
  });

  final String name;
  final int amount;
  final double percentage;
  final int colorValue;
}

class DashboardSnapshot {
  const DashboardSnapshot({
    required this.totalBalance,
    required this.periodIncome,
    required this.periodExpense,
    required this.changePercent,
    required this.periodLabel,
    required this.cashflowPoints,
    required this.cashflowDelta,
    required this.categoryShares,
    required this.primaryGoal,
    required this.nextInstallment,
    required this.recentTransactions,
  });

  final int totalBalance;
  final int periodIncome;
  final int periodExpense;
  final double changePercent;
  final String periodLabel;
  final List<DailyCashflowPoint> cashflowPoints;
  final int cashflowDelta;
  final List<CategoryShare> categoryShares;
  final SavingGoal? primaryGoal;
  final Installment? nextInstallment;
  final List<EnrichedTransaction> recentTransactions;
}

class BudgetProgressItem {
  const BudgetProgressItem({
    required this.budget,
    required this.category,
    required this.spentAmount,
  });

  final Budget budget;
  final Category category;
  final int spentAmount;

  double get ratio =>
      budget.limitAmount <= 0 ? 0 : spentAmount / budget.limitAmount;
  bool get isOverBudget => ratio >= 1.0;
  bool get isNearLimit => ratio >= 0.8 && ratio < 1.0;
}

class DeletedTransactionBackup {
  const DeletedTransactionBackup(this.transaction);
  final Transaction transaction;
}
