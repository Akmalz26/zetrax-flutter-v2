import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/adaptive_icons.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../data/models/finance_models.dart';

/// Native Period Segmented Control (`Minggu` | `Bulan`) + Income & Expense cards
/// matching Figma `01 · Beranda` (`6:2797`, `6:2807`, `6:2811`).
class PeriodSummarySection extends StatelessWidget {
  const PeriodSummarySection({
    super.key,
    required this.selectedPeriod,
    required this.periodLabel,
    required this.incomeAmount,
    required this.expenseAmount,
    required this.isBalanceHidden,
    required this.onPeriodChanged,
  });

  final SummaryPeriod selectedPeriod;
  final String periodLabel;
  final int incomeAmount;
  final int expenseAmount;
  final bool isBalanceHidden;
  final ValueChanged<SummaryPeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdaptiveSegmentedControl(
          labels: [
            context.tr('Minggu', 'Week'),
            context.tr('Bulan', 'Month'),
          ],
          selectedIndex: selectedPeriod == SummaryPeriod.week ? 0 : 1,
          onValueChanged: (index) {
            HapticFeedback.selectionClick();
            onPeriodChanged(
              index == 0 ? SummaryPeriod.week : SummaryPeriod.month,
            );
          },
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.only(left: 2),
          child: Text(
            periodLabel,
            style: AppTypography.footnote.copyWith(color: c.muted),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _MetricSummaryCard(
                label: context.tr('Pemasukan', 'Income'),
                amount: incomeAmount,
                isHidden: isBalanceHidden,
                icon: AdaptiveIcons.resolve('arrow.down'),
                iconColor: c.income,
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: _MetricSummaryCard(
                label: context.tr('Pengeluaran', 'Expense'),
                amount: expenseAmount,
                isHidden: isBalanceHidden,
                icon: AdaptiveIcons.resolve('arrow.up'),
                iconColor: c.expense,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricSummaryCard extends StatelessWidget {
  const _MetricSummaryCard({
    required this.label,
    required this.amount,
    required this.isHidden,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final int amount;
  final bool isHidden;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: iconColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.footnote.copyWith(color: c.muted),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.formatRupiah(amount, hidden: isHidden),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyEmphasized.tabular.copyWith(color: c.ink),
          ),
        ],
      ),
    );
  }
}
