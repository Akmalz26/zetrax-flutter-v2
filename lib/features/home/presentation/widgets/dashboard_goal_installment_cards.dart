import 'package:flutter/material.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../data/local/app_database.dart';
import '../../../../../data/models/finance_models.dart';
import '../../../../../shared/widgets/interactive_motion.dart';

/// Saving Goal Preview (`6:2847`), Next Installment Preview (`6:2854`),
/// and 5 Recent Transactions Card (`6:2861`) on Beranda.
class SavingGoalPreviewCard extends StatelessWidget {
  const SavingGoalPreviewCard({
    super.key,
    required this.goal,
    required this.isBalanceHidden,
    required this.onTap,
  });

  final SavingGoal goal;
  final bool isBalanceHidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final ratio = goal.targetAmount <= 0
        ? 0.0
        : (goal.currentAmount / goal.targetAmount).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();

    return InteractiveTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: AppSpacing.brCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Target tabungan', 'Saving goal'),
              style: AppTypography.title3.copyWith(color: c.ink),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    goal.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.subheadline.copyWith(color: c.ink),
                  ),
                ),
                Text(
                  '$pct%',
                  style: AppTypography.footnote.tabular.copyWith(color: c.brand),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: SizedBox(
                height: 6,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(end: ratio),
                  duration: context.reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, _) {
                    return LinearProgressIndicator(
                      value: value,
                      backgroundColor: c.surfaceSecondary,
                      valueColor: AlwaysStoppedAnimation<Color>(c.brand),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              '${CurrencyFormatter.formatRupiah(goal.currentAmount, hidden: isBalanceHidden)} ${context.tr('dari', 'of')} ${CurrencyFormatter.formatRupiah(goal.targetAmount, hidden: isBalanceHidden)}',
              style: AppTypography.footnote.tabular.copyWith(color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class NextInstallmentPreviewCard extends StatelessWidget {
  const NextInstallmentPreviewCard({
    super.key,
    required this.installment,
    required this.isBalanceHidden,
    required this.onTap,
  });

  final Installment installment;
  final bool isBalanceHidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final now = DateTime.now();
    final dueMonthDate = DateTime(now.year, now.month, installment.dueDay);
    final monthName = DateFormatter.formatMonthYear(dueMonthDate).split(' ').first;

    return InteractiveTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: AppSpacing.brCard,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              context.tr('Cicilan berikutnya', 'Next installment'),
              style: AppTypography.title3.copyWith(color: c.ink),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${installment.name} \u2022 ${installment.paidTenor} ${context.tr('dari', 'of')} ${installment.totalTenor}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.subheadline.copyWith(color: c.ink),
                  ),
                ),
                Text(
                  CurrencyFormatter.formatRupiah(
                    installment.monthlyAmount,
                    hidden: isBalanceHidden,
                  ),
                  style: AppTypography.bodyEmphasized.tabular.copyWith(
                    color: c.ink,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '${context.tr('Jatuh tempo', 'Due')} ${installment.dueDay} $monthName',
              style: AppTypography.footnote.copyWith(color: c.warning),
            ),
          ],
        ),
      ),
    );
  }
}

class RecentTransactionsSection extends StatelessWidget {
  const RecentTransactionsSection({
    super.key,
    required this.transactions,
    required this.isBalanceHidden,
    required this.onSeeAll,
    required this.onTapTransaction,
  });

  final List<EnrichedTransaction> transactions;
  final bool isBalanceHidden;
  final VoidCallback onSeeAll;
  final ValueChanged<EnrichedTransaction> onTapTransaction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.tr('Transaksi terbaru', 'Recent transactions'),
                style: AppTypography.title3.copyWith(color: c.ink),
              ),
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onSeeAll,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: Text(
                  context.tr('Lihat semua', 'See all'),
                  style: AppTypography.footnote.copyWith(color: c.brand),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (transactions.isEmpty)
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppSpacing.brCard,
            ),
            child: Text(
              context.tr(
                'Belum ada transaksi tercatat. Ketuk tombol (+) untuk mulai mencatat.',
                'No transactions recorded yet. Tap the (+) button to start tracking.',
              ),
              textAlign: TextAlign.center,
              style: AppTypography.footnote.copyWith(color: c.muted),
            ),
          )
        else
          Container(
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppSpacing.brCard,
            ),
            child: Column(
              children: [
                for (var i = 0; i < transactions.length; i++) ...[
                  if (i > 0)
                    Divider(height: 1, indent: 16, endIndent: 16, color: c.divider),
                  _RecentTransactionTile(
                    item: transactions[i],
                    isHidden: isBalanceHidden,
                    onTap: () => onTapTransaction(transactions[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _RecentTransactionTile extends StatelessWidget {
  const _RecentTransactionTile({
    required this.item,
    required this.isHidden,
    required this.onTap,
  });

  final EnrichedTransaction item;
  final bool isHidden;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final tx = item.transaction;
    final amountColor = item.isIncome
        ? c.income
        : (item.isExpense ? c.expense : c.ink);
    final formattedAmount = CurrencyFormatter.formatRupiah(
      tx.amount,
      showPlus: item.isIncome,
      forceMinus: item.isExpense,
      hidden: isHidden,
    );
    final timeStr = DateFormatter.formatRelativeOrTime(tx.occurredAt);

    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.brCard,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 62),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.body.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item.subtitleLabel} \u2022 $timeStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.footnote.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formattedAmount,
                style: AppTypography.subheadline.tabular.copyWith(
                  color: amountColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
