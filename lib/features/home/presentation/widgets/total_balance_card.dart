import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/adaptive_icons.dart';
import '../../../../../core/utils/formatters.dart';

/// Hero Total Balance Card (`Saldo utama` `6:2790` in Figma `01 · Beranda`).
/// Features 600ms smooth count-up animation, 44×44pt eye visibility toggle,
/// and monthly growth status capsule.
class TotalBalanceCard extends StatelessWidget {
  const TotalBalanceCard({
    super.key,
    required this.totalBalance,
    required this.changePercent,
    required this.isHidden,
    required this.onToggleHidden,
  });

  final int totalBalance;
  final double changePercent;
  final bool isHidden;
  final VoidCallback onToggleHidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final reduceMotion = context.reduceMotion;
    final isPositive = changePercent >= 0;
    final pctFormatted = context.isEn
        ? changePercent.abs().toStringAsFixed(1)
        : changePercent.abs().toStringAsFixed(1).replaceAll('.', ',');

    return AnimatedContainer(
      duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 186),
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 20),
      decoration: BoxDecoration(
        color: c.brand,
        borderRadius: AppSpacing.brHero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Total saldo', 'Total balance'),
                  style: AppTypography.subheadline.copyWith(
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ),
              Semantics(
                container: true,
                excludeSemantics: true,
                button: true,
                label: isHidden
                    ? context.tr('Tampilkan saldo', 'Show balance')
                    : context.tr('Sembunyikan saldo', 'Hide balance'),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onToggleHidden();
                  },
                  child: SizedBox(
                    width: 44,
                    height: 44,
                    child: Center(
                      child: Icon(
                        AdaptiveIcons.resolve(isHidden ? 'eye.slash' : 'eye'),
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          if (isHidden)
            Text(
              CurrencyFormatter.formatRupiah(totalBalance, hidden: true),
              style: AppTypography.largeTitle.tabular.copyWith(
                color: Colors.white,
              ),
            )
          else
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: totalBalance.toDouble()),
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              curve: Curves.easeOutCubic,
              builder: (context, animatedValue, _) {
                return Text(
                  CurrencyFormatter.formatRupiah(animatedValue.round()),
                  style: AppTypography.largeTitle.tabular.copyWith(
                    color: Colors.white,
                  ),
                );
              },
            ),
          const SizedBox(height: 8),
          Text(
            '${context.tr('Semua dompet', 'All wallets')} \u2022 ${CurrencyFormatter.activeCurrency.code == 'IDR' ? (context.isEn ? 'Indonesian Rupiah' : 'Rupiah') : CurrencyFormatter.activeCurrency.name}',
            style: AppTypography.footnote.copyWith(
              color: Colors.white.withValues(alpha: 0.85),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isPositive
                      ? Icons.check_rounded
                      : Icons.trending_down_rounded,
                  size: 14,
                  color: Colors.white,
                ),
                const SizedBox(width: 6),
                Text(
                  '${isPositive ? '' : CurrencyFormatter.unicodeMinus}$pctFormatted% ${context.tr('dari bulan lalu', 'from last month')}',
                  style: AppTypography.caption.copyWith(color: Colors.white),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
