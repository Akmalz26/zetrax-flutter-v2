import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/adaptive_icons.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../data/models/finance_models.dart';
import '../../../../../shared/widgets/swipe_action_card.dart';

/// Smooth swipeable transaction row revealing `Edit` & `Hapus` actions
/// plus long-press `AdaptiveContextMenu` (without duplicate action).
class SwipeableTransactionRow extends StatelessWidget {
  const SwipeableTransactionRow({
    super.key,
    required this.item,
    required this.isBalanceHidden,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final EnrichedTransaction item;
  final bool isBalanceHidden;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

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
      hidden: isBalanceHidden,
    );
    final timeStr = DateFormatter.formatTimeDot(tx.occurredAt);

    return SwipeActionCard(
      onTap: onTap,
      backdropColor: c.surfaceSecondary,
      actionWidth: 70,
      actions: [
        SwipeActionItem(
          label: 'Edit',
          icon: AdaptiveIcons.resolve('pencil'),
          backgroundColor: c.brand,
          onTap: onEdit,
        ),
        SwipeActionItem(
          label: context.tr('Hapus', 'Delete'),
          icon: AdaptiveIcons.resolve('trash'),
          backgroundColor: c.expense,
          onTap: onDelete,
        ),
      ],
      contextMenuActions: [
        AdaptiveContextMenuAction(
          title: context.tr('Edit transaksi', 'Edit transaction'),
          icon: AdaptiveIcons.resolve('pencil'),
          onPressed: onEdit,
        ),
        AdaptiveContextMenuAction(
          title: context.tr('Hapus transaksi', 'Delete transaction'),
          icon: AdaptiveIcons.resolve('trash'),
          isDestructive: true,
          onPressed: onDelete,
        ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 68),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        color: c.surface,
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
                  const SizedBox(height: 3),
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
    );
  }
}
