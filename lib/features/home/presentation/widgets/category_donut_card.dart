import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../data/models/finance_models.dart';

/// Category Expense Donut Card (`Pengeluaran per kategori` `6:2828` in Figma `01 · Beranda`).
/// Displays `Ke mana uangmu pergi?` with a 124pt ring chart (`Bulan ini` center)
/// and a 4-color legend (`#136F46`, `#CFEA8D`, `#C77931`, `#D4E7DC`).
class CategoryDonutCard extends StatelessWidget {
  const CategoryDonutCard({
    super.key,
    required this.shares,
    required this.centerLabel,
  });

  final List<CategoryShare> shares;
  final String centerLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;

    Color sliceColor(int index) {
      return switch (index) {
        0 => c.brand,
        1 => c.lime,
        2 => c.warning,
        _ => c.softAccent,
      };
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('Ke mana uangmu pergi?', 'Where does your money go?'),
            style: AppTypography.title3.copyWith(color: c.ink),
          ),
          const SizedBox(height: 20),
          if (shares.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Text(
                  context.tr(
                    'Belum ada pengeluaran pada periode ini.',
                    'No expenses in this period yet.',
                  ),
                  style: AppTypography.footnote.copyWith(color: c.muted),
                ),
              ),
            )
          else
            Row(
              children: [
                SizedBox(
                  width: 124,
                  height: 124,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        PieChartData(
                          startDegreeOffset: -90,
                          sectionsSpace: 1.5,
                          centerSpaceRadius: 42,
                          sections: [
                            for (var i = 0; i < shares.length; i++)
                              PieChartSectionData(
                                value: shares[i].amount.toDouble(),
                                color: sliceColor(i),
                                radius: 18,
                                showTitle: false,
                              ),
                          ],
                        ),
                        duration: context.reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 500),
                        curve: Curves.easeOutCubic,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          centerLabel,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: AppTypography.caption.copyWith(color: c.muted),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 22),
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < shares.length; i++) ...[
                        if (i > 0) const SizedBox(height: 14),
                        Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: sliceColor(i),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                context.categoryLabel(shares[i].name),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.footnote.copyWith(
                                  color: c.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${shares[i].percentage.round()}%',
                              style: AppTypography.footnote.tabular.copyWith(
                                color: c.muted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
