import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../data/models/finance_models.dart';

/// 7-Day Cashflow Trend Card (`Tren saldo` / `Arus kas` `6:2815` in Figma `01 · Beranda`).
/// Renders smooth curved line with `#E8F4EE` horizontal guide lines, left compact IDR labels,
/// active endpoint dot, and weekday bottom labels (`Sen–Min`).
class CashflowChartCard extends StatelessWidget {
  const CashflowChartCard({
    super.key,
    required this.points,
    required this.deltaAmount,
    required this.isBalanceHidden,
  });

  final List<DailyCashflowPoint> points;
  final int deltaAmount;
  final bool isBalanceHidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isPositive = deltaAmount >= 0;
    final deltaText = CurrencyFormatter.formatRupiah(
      deltaAmount.abs(),
      showPlus: isPositive,
      forceMinus: !isPositive,
      hidden: isBalanceHidden,
    );

    double minY = 0;
    double maxY = 1500000;
    if (points.isNotEmpty) {
      final values = points.map((p) => p.cumulativeBalance.toDouble()).toList();
      final rawMin = values.reduce(math.min);
      final rawMax = values.reduce(math.max);
      if (rawMax == rawMin) {
        minY = math.max(0, rawMin - 250000);
        maxY = rawMax + 500000;
      } else {
        final pad = (rawMax - rawMin) * 0.25;
        minY = math.max(0, rawMin - pad);
        maxY = rawMax + pad;
      }
    }
    final interval = ((maxY - minY) / 3).clamp(100000.0, double.infinity);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  context.tr('Arus kas', 'Cashflow'),
                  style: AppTypography.title3.copyWith(color: c.ink),
                ),
              ),
              Text(
                deltaText,
                style: AppTypography.footnote.tabular.copyWith(
                  color: isPositive ? c.income : c.expense,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.tr('7 hari terakhir', 'Last 7 days'),
            style: AppTypography.footnote.copyWith(color: c.muted),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 138,
            child: points.isEmpty
                ? Center(
                    child: Text(
                      context.tr(
                        'Belum ada data arus kas',
                        'No cashflow data yet',
                      ),
                      style: AppTypography.footnote.copyWith(color: c.muted),
                    ),
                  )
                : LineChart(
                    LineChartData(
                      minX: 0,
                      maxX: (points.length - 1).toDouble(),
                      minY: minY,
                      maxY: maxY,
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: interval,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: c.surfaceSecondary,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 52,
                            interval: interval,
                            getTitlesWidget: (value, meta) {
                              if (value == meta.min) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                meta: meta,
                                space: 8,
                                child: Text(
                                  isBalanceHidden
                                      ? '\u2022\u2022\u2022'
                                      : CurrencyFormatter.formatCompactIdr(
                                          value,
                                        ),
                                  style: AppTypography.caption.tabular.copyWith(
                                    color: c.muted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 26,
                            interval: 1,
                            getTitlesWidget: (value, meta) {
                              final idx = value.round();
                              if (idx < 0 || idx >= points.length) {
                                return const SizedBox.shrink();
                              }
                              final wd = points[idx].date.weekday;
                              return SideTitleWidget(
                                meta: meta,
                                space: 10,
                                child: Text(
                                  DateFormatter.localizedWeekdaysShort[wd - 1],
                                  style: AppTypography.caption.copyWith(
                                    color: c.muted,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        enabled: !isBalanceHidden,
                        touchTooltipData: LineTouchTooltipData(
                          getTooltipColor: (_) => c.ink,
                          getTooltipItems: (spots) {
                            return spots.map((s) {
                              final idx = s.spotIndex.clamp(
                                0,
                                points.length - 1,
                              );
                              final pt = points[idx];
                              return LineTooltipItem(
                                '${DateFormatter.formatDayShortMonth(pt.date)}\n${CurrencyFormatter.formatRupiah(pt.cumulativeBalance)}',
                                AppTypography.caption.tabular.copyWith(
                                  color: Colors.white,
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                      lineBarsData: [
                        LineChartBarData(
                          spots: [
                            for (var i = 0; i < points.length; i++)
                              FlSpot(
                                i.toDouble(),
                                points[i].cumulativeBalance.toDouble(),
                              ),
                          ],
                          isCurved: true,
                          curveSmoothness: 0.35,
                          preventCurveOverShooting: true,
                          color: c.brand,
                          barWidth: 3,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: true,
                            checkToShowDot: (spot, barData) =>
                                barData.spots.isNotEmpty &&
                                spot == barData.spots.last,
                            getDotPainter: (_, _, _, _) =>
                                FlDotCirclePainter(
                                  radius: 4.5,
                                  color: c.brand,
                                  strokeWidth: 2,
                                  strokeColor: c.surface,
                                ),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                c.brand.withValues(alpha: 0.14),
                                c.brand.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    duration: context.reduceMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 550),
                    curve: Curves.easeOutCubic,
                  ),
          ),
        ],
      ),
    );
  }
}
