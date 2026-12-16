import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/l10n/app_l10n.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/utils/formatters.dart';
import '../../../../../data/local/app_database.dart';
import '../../../../../data/models/finance_models.dart';
import '../../../../../shared/providers/app_providers.dart';
import '../../../../../shared/widgets/modal_sheet_helper.dart';

/// 3-Detent Filter Bottom Sheet matching Figma frames:
/// - `07 · Filter — ringkas`
/// - `08 · Filter — sedang`
/// - `09 · Filter — penuh`
class TransactionFilterSheet extends ConsumerStatefulWidget {
  const TransactionFilterSheet({
    super.key,
    required this.initialFilter,
  });

  final TransactionFilter initialFilter;

  static Future<TransactionFilter?> show(
    BuildContext context,
    WidgetRef ref, {
    required TransactionFilter currentFilter,
  }) {
    return showZetraxModalSheet<TransactionFilter>(
      context: context,
      ref: ref,
      builder: (_) => TransactionFilterSheet(initialFilter: currentFilter),
    );
  }

  @override
  ConsumerState<TransactionFilterSheet> createState() =>
      _TransactionFilterSheetState();
}

class _TransactionFilterSheetState
    extends ConsumerState<TransactionFilterSheet> {
  late FilterPeriodMode _periodMode;
  DateTime? _startDate;
  DateTime? _endDate;
  late QuickTransactionFilter _quickType;
  String? _walletId;
  late Set<String> _categoryIds;

  @override
  void initState() {
    super.initState();
    final f = widget.initialFilter;
    _periodMode = f.periodMode;
    _startDate =
        f.startDate ?? DateTime.now().subtract(const Duration(days: 7));
    _endDate = f.endDate ?? DateTime.now();
    _quickType = f.quickType;
    _walletId = f.walletId;
    _categoryIds = Set<String>.from(f.categoryIds);
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart
        ? (_startDate ?? DateTime.now())
        : (_endDate ?? DateTime.now());
    final picked = await AdaptiveDatePicker.show(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _pickWallet(List<Wallet> wallets) async {
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(ctx.tr('Filter berdasarkan Dompet', 'Filter by Wallet')),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              setState(() => _walletId = null);
              Navigator.of(ctx).pop();
            },
            child: Text(ctx.tr('Semua dompet', 'All wallets')),
          ),
          for (final w in wallets)
            CupertinoActionSheetAction(
              onPressed: () {
                setState(() => _walletId = w.id);
                Navigator.of(ctx).pop();
              },
              child: Text(w.name),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(ctx.tr('Batal', 'Cancel')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final categories =
        ref.watch(categoriesByTypeProvider(null)).asData?.value ??
            const <Category>[];
    final selectedWalletName = wallets
            .where((w) => w.id == _walletId)
            .firstOrNull
            ?.name ??
        context.tr('Semua dompet', 'All wallets');
    final bottomSafe = MediaQuery.paddingOf(context).bottom;

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      snap: true,
      snapSizes: const [0.48, 0.72, 0.92],
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppSpacing.brSheet,
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 38,
                height: 5,
                decoration: BoxDecoration(
                  color: c.softAccent,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  14,
                  AppSpacing.screenPadding,
                  8,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('Filter transaksi', 'Filter transactions'),
                        style: AppTypography.title2.copyWith(color: c.ink),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      height: 40,
                      child: AdaptiveButton.sfSymbol(
                        onPressed: () => Navigator.of(context).pop(),
                        sfSymbol: SFSymbol('multiply', size: 17, color: c.ink),
                        useSmoothRectangleBorder: false,
                        borderRadius: BorderRadius.circular(20),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    8,
                    AppSpacing.screenPadding,
                    20,
                  ),
                  children: [
                    Text(
                      context.tr('Periode', 'Period'),
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 10),
                    AdaptiveSegmentedControl(
                      labels: [
                        context.tr('Bulan ini', 'This month'),
                        context.tr('Rentang tanggal', 'Date range'),
                      ],
                      selectedIndex:
                          _periodMode == FilterPeriodMode.thisMonth ? 0 : 1,
                      onValueChanged: (idx) {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _periodMode = idx == 0
                              ? FilterPeriodMode.thisMonth
                              : FilterPeriodMode.customRange;
                        });
                      },
                    ),
                    if (_periodMode == FilterPeriodMode.customRange) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _DateBox(
                              label: context.tr('Mulai', 'Start'),
                              date: _startDate ?? DateTime.now(),
                              onTap: () => _pickDate(isStart: true),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _DateBox(
                              label: context.tr('Sampai', 'End'),
                              date: _endDate ?? DateTime.now(),
                              onTap: () => _pickDate(isStart: false),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 22),
                    Text(
                      context.tr('Jenis transaksi', 'Transaction type'),
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        for (final entry in [
                          (QuickTransactionFilter.all, context.tr('Semua', 'All')),
                          (QuickTransactionFilter.income, context.tr('Pemasukan', 'Income')),
                          (QuickTransactionFilter.expense, context.tr('Pengeluaran', 'Expense')),
                        ]) ...[
                          if (entry.$1 != QuickTransactionFilter.all)
                            const SizedBox(width: 8),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _quickType = entry.$1);
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160),
                                height: 38,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _quickType == entry.$1
                                      ? c.brand
                                      : c.surfaceSecondary,
                                  borderRadius: AppSpacing.brChip,
                                ),
                                child: Text(
                                  entry.$2,
                                  style: AppTypography.footnote.copyWith(
                                    color: _quickType == entry.$1
                                        ? Colors.white
                                        : c.ink,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr('Dompet', 'Wallet'),
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 10),
                    GestureDetector(
                      onTap: () => _pickWallet(wallets),
                      child: Container(
                        height: 50,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          color: c.surfaceSecondary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                selectedWalletName,
                                style: AppTypography.subheadline.copyWith(
                                  color: c.ink,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: c.brand,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      context.tr('Kategori', 'Category'),
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 10),
                    _CategoryCheckTile(
                      label: context.tr('Semua kategori', 'All categories'),
                      selected: _categoryIds.isEmpty,
                      onTap: () => setState(() => _categoryIds.clear()),
                    ),
                    for (final cat in categories) ...[
                      const SizedBox(height: 6),
                      _CategoryCheckTile(
                        label: context.categoryLabel(cat.name),
                        selected: _categoryIds.contains(cat.id),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() {
                            if (_categoryIds.contains(cat.id)) {
                              _categoryIds.remove(cat.id);
                            } else {
                              _categoryIds.add(cat.id);
                            }
                          });
                        },
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.screenPadding,
                  10,
                  AppSpacing.screenPadding,
                  bottomSafe > 0 ? bottomSafe : 16,
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: SizedBox(
                        height: 50,
                        child: AdaptiveButton(
                          onPressed: () {
                            HapticFeedback.mediumImpact();
                            Navigator.of(context).pop(
                              TransactionFilter(
                                quickType: _quickType,
                                periodMode: _periodMode,
                                startDate: _periodMode ==
                                        FilterPeriodMode.customRange
                                    ? _startDate
                                    : null,
                                endDate: _periodMode ==
                                        FilterPeriodMode.customRange
                                    ? _endDate
                                    : null,
                                walletId: _walletId,
                                categoryIds: _categoryIds,
                              ),
                            );
                          },
                          label: context.tr('Terapkan', 'Apply'),
                          color: c.brand,
                          textColor: Colors.white,
                          borderRadius: BorderRadius.circular(25),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _periodMode = FilterPeriodMode.thisMonth;
                            _quickType = QuickTransactionFilter.all;
                            _walletId = null;
                            _categoryIds.clear();
                          });
                        },
                        child: Center(
                          child: Text(
                            'Reset',
                            style: AppTypography.body.copyWith(color: c.brand),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: AppSpacing.brKeypad,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: AppTypography.caption.copyWith(color: c.muted)),
            const SizedBox(height: 2),
            Text(
              DateFormatter.formatShortDate(date),
              style: AppTypography.subheadline.copyWith(color: c.ink),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryCheckTile extends StatelessWidget {
  const _CategoryCheckTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: c.surfaceSecondary,
          borderRadius: AppSpacing.brKeypad,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTypography.subheadline.copyWith(color: c.ink),
              ),
            ),
            Icon(
              selected
                  ? Icons.check_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: c.brand,
            ),
          ],
        ),
      ),
    );
  }
}
