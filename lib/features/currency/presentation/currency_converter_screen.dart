import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/currency_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/remote/frankfurter_currency_service.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/modal_sheet_helper.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Halaman Konversi Mata Uang real-time bertenaga Frankfurter API (kurs referensi ECB):
/// - Konversi instan 30+ mata uang global dengan cache offline
/// - Animasi tukar (swap) halus, pilihan cepat nominal, salin hasil
/// - Grafik tren kurs historis (7 hari & 30 hari) + perbandingan mata uang populer
class CurrencyConverterScreen extends ConsumerStatefulWidget {
  const CurrencyConverterScreen({super.key});

  @override
  ConsumerState<CurrencyConverterScreen> createState() =>
      _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState
    extends ConsumerState<CurrencyConverterScreen> {
  final TextEditingController _amountCtrl = TextEditingController(
    text: '1.000.000',
  );

  String _fromCode = 'IDR';
  String _toCode = 'USD';
  double _swapTurns = 0;
  int _historyDays = 30;
  bool _refreshingRates = false;
  bool _loadingHistory = false;
  List<HistoricalRatePoint> _history = const [];

  static const List<String> _popularCodes = <String>[
    'IDR',
    'USD',
    'TWD',
    'SGD',
    'MYR',
    'EUR',
    'JPY',
    'GBP',
    'AUD',
    'KRW',
    'THB',
    'CNY',
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      _refreshRates(force: false);
      _loadHistory();
    });
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  double get _parsedAmount =>
      CurrencyThousandInputFormatter.parseFormattedAmount(
        _amountCtrl.text,
        currencyCode: _fromCode,
      );

  Future<void> _refreshRates({bool force = true}) async {
    if (_refreshingRates) return;
    setState(() => _refreshingRates = true);
    try {
      await ref.read(exchangeRatesProvider.notifier).refresh(force: force);
      if (force && mounted) {
        HapticFeedback.selectionClick();
        ZetraxToast.show(
          context,
          message: context.tr(
            'Kurs terbaru dari Frankfurter (ECB) diperbarui.',
            'Latest Frankfurter (ECB) rates updated.',
          ),
          type: ZetraxToastType.success,
        );
      }
    } finally {
      if (mounted) setState(() => _refreshingRates = false);
    }
  }

  Future<void> _loadHistory() async {
    if (_fromCode == _toCode) {
      setState(() => _history = const []);
      return;
    }
    setState(() => _loadingHistory = true);
    try {
      // Display chart as 1 unit of stronger/foreign currency to IDR when IDR is source
      final chartFrom = _fromCode == 'IDR' ? _toCode : _fromCode;
      final chartTo = _fromCode == 'IDR' ? _fromCode : _toCode;
      final points = await ref
          .read(frankfurterCurrencyServiceProvider)
          .fetchHistoricalRates(
            from: chartFrom,
            to: chartTo,
            days: _historyDays,
          );
      if (mounted) setState(() => _history = points);
    } finally {
      if (mounted) setState(() => _loadingHistory = false);
    }
  }

  void _swapCurrencies() {
    HapticFeedback.mediumImpact();
    final currentAmt = _parsedAmount;
    setState(() {
      final tmp = _fromCode;
      _fromCode = _toCode;
      _toCode = tmp;
      _swapTurns += 0.5;
      // Pick sensible default amount on swap and format with new source currency separator
      if (_fromCode == 'IDR' && currentAmt < 1000) {
        _amountCtrl.text = CurrencyThousandInputFormatter.formatNumberForInput(
          1000000,
          currencyCode: _fromCode,
        );
      } else if (_fromCode != 'IDR' && currentAmt >= 100000) {
        _amountCtrl.text = CurrencyThousandInputFormatter.formatNumberForInput(
          100,
          currencyCode: _fromCode,
        );
      } else {
        _amountCtrl.text = CurrencyThousandInputFormatter.formatNumberForInput(
          currentAmt,
          currencyCode: _fromCode,
        );
      }
    });
    _loadHistory();
  }

  Future<void> _pickCurrency({required bool isFrom}) async {
    HapticFeedback.selectionClick();
    final current = isFrom ? _fromCode : _toCode;
    final selected = await showZetraxModalSheet<String>(
      context: context,
      ref: ref,
      builder: (_) => _CurrencySearchPickerSheet(
        title: isFrom
            ? context.tr('Mata Uang Asal', 'Source Currency')
            : context.tr('Mata Uang Tujuan', 'Target Currency'),
        selectedCode: current,
      ),
    );
    if (selected == null || !mounted) return;
    final currentAmt = _parsedAmount;
    setState(() {
      if (isFrom) {
        if (selected == _toCode) _toCode = _fromCode;
        _fromCode = selected;
        _amountCtrl.text = CurrencyThousandInputFormatter.formatNumberForInput(
          currentAmt,
          currencyCode: _fromCode,
        );
      } else {
        if (selected == _fromCode) _fromCode = _toCode;
        _toCode = selected;
      }
    });
    _loadHistory();
  }

  String _formatRateLine(double rate, String targetCode) {
    final meta = FrankfurterCurrencyService.metaOf(targetCode);
    if (rate >= 100) {
      return CurrencyFormatter.formatCurrencyValue(
        rate,
        symbol: meta.symbol,
        decimals: meta.decimals,
        thousandSeparator: meta.separator,
      );
    }
    if (rate >= 1) {
      return '${meta.symbol}${rate.toStringAsFixed(4)}';
    }
    return '${meta.symbol}${rate.toStringAsFixed(6)}';
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final snapshot = ref.watch(exchangeRatesProvider);
    final fromMeta = FrankfurterCurrencyService.metaOf(_fromCode);
    final toMeta = FrankfurterCurrencyService.metaOf(_toCode);

    final amount = _parsedAmount;
    final converted = snapshot.convert(
      amount: amount,
      from: _fromCode,
      to: _toCode,
    );
    final unitRate = snapshot.rateBetween(from: _fromCode, to: _toCode);
    final inverseRate = snapshot.rateBetween(from: _toCode, to: _fromCode);

    final formattedResult = CurrencyFormatter.formatCurrencyValue(
      converted,
      symbol: toMeta.symbol,
      decimals: toMeta.decimals,
      thousandSeparator: toMeta.separator,
    );

    final quickChips = (_fromCode == 'IDR' || _fromCode == 'KRW')
        ? [
            (
              '100 rb',
              CurrencyThousandInputFormatter.formatNumberForInput(
                100000,
                currencyCode: _fromCode,
              ),
            ),
            (
              '500 rb',
              CurrencyThousandInputFormatter.formatNumberForInput(
                500000,
                currencyCode: _fromCode,
              ),
            ),
            (
              '1 jt',
              CurrencyThousandInputFormatter.formatNumberForInput(
                1000000,
                currencyCode: _fromCode,
              ),
            ),
            (
              '5 jt',
              CurrencyThousandInputFormatter.formatNumberForInput(
                5000000,
                currencyCode: _fromCode,
              ),
            ),
          ]
        : [
            ('10', '10'),
            ('50', '50'),
            ('100', '100'),
            (
              '1.000',
              CurrencyThousandInputFormatter.formatNumberForInput(
                1000,
                currencyCode: _fromCode,
              ),
            ),
          ];

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Konversi Mata Uang', 'Currency Converter'),
        useNativeToolbar: true,
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'arrow.clockwise',
            icon: Icons.refresh_rounded,
            label: context.tr('Perbarui Kurs', 'Refresh Rates'),
            onPressed: () => _refreshRates(force: true),
          ),
        ],
      ),
      body: ListView(
        physics: PlatformInfo.isIOS
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.screenPadding,
          topPad,
          AppSpacing.screenPadding,
          44,
        ),
        children: [
          // 1. Live Converter Card
          StaggeredEntrance(
            index: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(
                        context.tr('DARI', 'FROM'),
                        style: AppTypography.eyebrow.copyWith(color: c.muted),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.brandSoft,
                              borderRadius: AppSpacing.brPill,
                            ),
                            child: Text(
                              snapshot.isFromCache
                                  ? 'Frankfurter • Cache (${snapshot.date})'
                                  : 'Frankfurter ECB • ${snapshot.date}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.caption.copyWith(
                                color: c.brand,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _CurrencySelectorPill(
                        meta: fromMeta,
                        onTap: () => _pickCurrency(isFrom: true),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            color: c.surfaceSecondary,
                            borderRadius: AppSpacing.brCompact,
                          ),
                          child: TextField(
                            key: const ValueKey('converter_amount_field'),
                            controller: _amountCtrl,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: fromMeta.decimals > 0,
                            ),
                            inputFormatters: [
                              CurrencyThousandInputFormatter(
                                currencyCodeProvider: () => _fromCode,
                              ),
                            ],
                            textAlign: TextAlign.right,
                            style: AppTypography.title3.tabular.copyWith(
                              color: c.ink,
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: AppTypography.title3.copyWith(
                                color: c.muted,
                              ),
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 12,
                              ),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Quick Nominal Chips
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final chip in quickChips)
                        GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _amountCtrl.text = chip.$2);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: _amountCtrl.text == chip.$2
                                  ? c.brand
                                  : c.surfaceSecondary,
                              borderRadius: AppSpacing.brChip,
                            ),
                            child: Text(
                              chip.$1,
                              style: AppTypography.caption.copyWith(
                                color: _amountCtrl.text == chip.$2
                                    ? Colors.white
                                    : c.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Animated Swap Divider
                  Row(
                    children: [
                      Expanded(child: Divider(color: c.divider, height: 1)),
                      const SizedBox(width: 12),
                      InteractiveTapScale(
                        onTap: _swapCurrencies,
                        child: Container(
                          key: const ValueKey('swap_currencies_btn'),
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: c.brand,
                            shape: BoxShape.circle,
                          ),
                          child: AnimatedRotation(
                            turns: _swapTurns,
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            child: const Icon(
                              CupertinoIcons.arrow_up_arrow_down,
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: Divider(color: c.divider, height: 1)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('HASIL KONVERSI', 'CONVERTED RESULT'),
                    style: AppTypography.eyebrow.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _CurrencySelectorPill(
                        meta: toMeta,
                        onTap: () => _pickCurrency(isFrom: false),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(text: formattedResult),
                            );
                            HapticFeedback.lightImpact();
                            if (context.mounted) {
                              ZetraxToast.show(
                                context,
                                message: context.tr(
                                  'Hasil $formattedResult disalin.',
                                  'Copied $formattedResult.',
                                ),
                                type: ZetraxToastType.info,
                              );
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              color: c.brandSoft,
                              borderRadius: AppSpacing.brCompact,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    formattedResult,
                                    key: const ValueKey('converter_result_text'),
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.title2.tabular.copyWith(
                                      color: c.brand,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  CupertinoIcons.doc_on_doc,
                                  size: 15,
                                  color: c.brand,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Exact 1-unit exchange rate reference
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: c.surfaceSecondary,
                      borderRadius: AppSpacing.brCompact,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '1 $_toCode = ${_formatRateLine(inverseRate, _fromCode)}',
                          style: AppTypography.footnoteEmphasized.tabular
                              .copyWith(color: c.ink),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '1 $_fromCode = ${_formatRateLine(unitRate, _toCode)}',
                          style: AppTypography.caption.tabular.copyWith(
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 2. Historical Trend Chart (Frankfurter Time-Series)
          StaggeredEntrance(
            index: 1,
            child: _HistoricalRateChartCard(
              fromCode: _fromCode == 'IDR' ? _toCode : _fromCode,
              toCode: _fromCode == 'IDR' ? _fromCode : _toCode,
              points: _history,
              loading: _loadingHistory,
              selectedDays: _historyDays,
              onSelectDays: (days) {
                HapticFeedback.selectionClick();
                setState(() => _historyDays = days);
                _loadHistory();
              },
            ),
          ),
          const SizedBox(height: 20),

          // 3. Popular Currencies Quick Comparison
          StaggeredEntrance(
            index: 2,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 8, bottom: 8),
                  child: Text(
                    context.tr(
                      'PERBANDINGAN MATA UANG POPULER',
                      'POPULAR CURRENCIES COMPARISON',
                    ),
                    style: AppTypography.eyebrow.copyWith(color: c.muted),
                  ),
                ),
                Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: [
                      for (final entry in _popularCodes
                          .where((code) => code != _fromCode)
                          .toList()
                          .asMap()
                          .entries) ...[
                        if (entry.key > 0)
                          Divider(
                            height: 1,
                            indent: 58,
                            endIndent: 18,
                            color: c.divider,
                          ),
                        Builder(
                          builder: (context) {
                            final code = entry.value;
                            final meta =
                                FrankfurterCurrencyService.metaOf(code);
                            final val = snapshot.convert(
                              amount: amount,
                              from: _fromCode,
                              to: code,
                            );
                            final isTarget = code == _toCode;

                            return InteractiveTapScale(
                              pressedScale: 0.985,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _toCode = code);
                                _loadHistory();
                              },
                              child: Container(
                                color: isTarget
                                    ? c.brandSoft.withValues(alpha: 0.45)
                                    : Colors.transparent,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 13,
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      meta.flag,
                                      style: const TextStyle(fontSize: 22),
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            meta.code,
                                            style: AppTypography.bodyEmphasized
                                                .copyWith(
                                              color:
                                                  isTarget ? c.brand : c.ink,
                                            ),
                                          ),
                                          Text(
                                            meta.name,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTypography.caption
                                                .copyWith(color: c.muted),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Text(
                                      CurrencyFormatter.formatCurrencyValue(
                                        val,
                                        symbol: meta.symbol,
                                        decimals: meta.decimals,
                                        thousandSeparator: meta.separator,
                                      ),
                                      style: AppTypography.subheadlineEmphasized
                                          .tabular
                                          .copyWith(
                                        color: isTarget ? c.brand : c.ink,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CurrencySelectorPill extends StatelessWidget {
  const _CurrencySelectorPill({
    required this.meta,
    required this.onTap,
  });

  final CurrencyMeta meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InteractiveTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: AppSpacing.brCompact,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(meta.flag, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Text(
              meta.code,
              style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
            ),
            const SizedBox(width: 4),
            Icon(
              CupertinoIcons.chevron_down,
              size: 13,
              color: c.muted,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoricalRateChartCard extends StatelessWidget {
  const _HistoricalRateChartCard({
    required this.fromCode,
    required this.toCode,
    required this.points,
    required this.loading,
    required this.selectedDays,
    required this.onSelectDays,
  });

  final String fromCode;
  final String toCode;
  final List<HistoricalRatePoint> points;
  final bool loading;
  final int selectedDays;
  final ValueChanged<int> onSelectDays;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final toMeta = FrankfurterCurrencyService.metaOf(toCode);

    double? deltaPct;
    double minVal = 0;
    double maxVal = 1;
    if (points.length >= 2) {
      final first = points.first.rate;
      final last = points.last.rate;
      deltaPct = first > 0 ? ((last - first) / first) * 100 : 0;
      minVal = points.map((p) => p.rate).reduce((a, b) => a < b ? a : b);
      maxVal = points.map((p) => p.rate).reduce((a, b) => a > b ? a : b);
      if ((maxVal - minVal).abs() < 0.00001) {
        minVal *= 0.99;
        maxVal *= 1.01;
      }
    }

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${context.tr('Tren Kurs', 'Rate Trend')} $fromCode → $toCode',
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    if (deltaPct != null)
                      Text(
                        '${deltaPct >= 0 ? '+' : ''}${deltaPct.toStringAsFixed(2)}% ${context.tr('dalam $selectedDays hari', 'in $selectedDays days')}',
                        style: AppTypography.caption.tabular.copyWith(
                          color: deltaPct >= 0 ? c.income : c.expense,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final d in const [7, 30])
                    Padding(
                      padding: const EdgeInsets.only(left: 6),
                      child: GestureDetector(
                        onTap: () => onSelectDays(d),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: selectedDays == d
                                ? c.brand
                                : c.surfaceSecondary,
                            borderRadius: AppSpacing.brChip,
                          ),
                          child: Text(
                            '${d}H',
                            style: AppTypography.caption.copyWith(
                              color:
                                  selectedDays == d ? Colors.white : c.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 136,
            child: loading
                ? const Center(child: CupertinoActivityIndicator(radius: 10))
                : points.length < 2
                    ? Center(
                        child: Text(
                          'Grafik tren tersedia saat terhubung ke internet.',
                          style: AppTypography.caption.copyWith(color: c.muted),
                        ),
                      )
                    : LineChart(
                        LineChartData(
                          minY: minVal - ((maxVal - minVal) * 0.12),
                          maxY: maxVal + ((maxVal - minVal) * 0.12),
                          gridData: FlGridData(
                            show: true,
                            drawVerticalLine: false,
                            horizontalInterval: (maxVal - minVal) / 3,
                            getDrawingHorizontalLine: (_) => FlLine(
                              color: c.divider,
                              strokeWidth: 1,
                            ),
                          ),
                          titlesData: const FlTitlesData(show: false),
                          borderData: FlBorderData(show: false),
                          lineTouchData: LineTouchData(
                            touchTooltipData: LineTouchTooltipData(
                              getTooltipColor: (_) => c.ink,
                              getTooltipItems: (spots) => spots.map((s) {
                                final pt = points[s.x.toInt().clamp(0, points.length - 1)];
                                final valStr = CurrencyFormatter.formatCurrencyValue(
                                  pt.rate,
                                  symbol: toMeta.symbol,
                                  decimals: toMeta.decimals == 0 ? 0 : 4,
                                  thousandSeparator: toMeta.separator,
                                );
                                return LineTooltipItem(
                                  '${DateFormatter.formatDayShortMonth(pt.date)}\n$valStr',
                                  AppTypography.caption.copyWith(
                                    color: c.surface,
                                    fontWeight: FontWeight.w600,
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: true,
                              curveSmoothness: 0.25,
                              color: c.brand,
                              barWidth: 2.5,
                              isStrokeCapRound: true,
                              dotData: const FlDotData(show: false),
                              belowBarData: BarAreaData(
                                show: true,
                                color: c.brand.withValues(alpha: 0.12),
                              ),
                              spots: [
                                for (var i = 0; i < points.length; i++)
                                  FlSpot(i.toDouble(), points[i].rate),
                              ],
                            ),
                          ],
                        ),
                      ),
          ),
        ],
      ),
    );
  }
}

class _CurrencySearchPickerSheet extends StatefulWidget {
  const _CurrencySearchPickerSheet({
    required this.title,
    required this.selectedCode,
  });

  final String title;
  final String selectedCode;

  @override
  State<_CurrencySearchPickerSheet> createState() =>
      _CurrencySearchPickerSheetState();
}

class _CurrencySearchPickerSheetState
    extends State<_CurrencySearchPickerSheet> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;
    final filtered = FrankfurterCurrencyService.supportedCurrencies.where((m) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return m.code.toLowerCase().contains(q) ||
          m.name.toLowerCase().contains(q);
    }).toList();

    return Container(
      height: (MediaQuery.sizeOf(context).height * 0.76).clamp(420.0, 680.0),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 5,
              decoration: BoxDecoration(
                color: c.softAccent,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            widget.title,
            style: AppTypography.title2.copyWith(color: c.ink),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: c.surfaceSecondary,
              borderRadius: AppSpacing.brCompact,
            ),
            child: Row(
              children: [
                Icon(CupertinoIcons.search, size: 18, color: c.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    style: AppTypography.body.copyWith(color: c.ink),
                    decoration: InputDecoration(
                      hintText: 'Cari kode atau nama mata uang...',
                      hintStyle: AppTypography.subheadline.copyWith(
                        color: c.muted,
                      ),
                      border: InputBorder.none,
                    ),
                    onChanged: (v) => setState(() => _query = v.trim()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: ListView.separated(
              itemCount: filtered.length,
              separatorBuilder: (_, _) =>
                  Divider(height: 1, indent: 48, color: c.divider),
              itemBuilder: (context, idx) {
                final m = filtered[idx];
                final isSelected = m.code == widget.selectedCode;
                return InkWell(
                  onTap: () => Navigator.of(context).pop(m.code),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Text(m.flag, style: const TextStyle(fontSize: 22)),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                m.code,
                                style: AppTypography.bodyEmphasized.copyWith(
                                  color: isSelected ? c.brand : c.ink,
                                ),
                              ),
                              Text(
                                m.name,
                                style: AppTypography.caption.copyWith(
                                  color: c.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          Icon(
                            CupertinoIcons.checkmark_alt,
                            size: 18,
                            color: c.brand,
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
