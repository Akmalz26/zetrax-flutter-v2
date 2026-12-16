import 'dart:async';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/adaptive_icons.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/finance_models.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/collapsing_large_header.dart';
import 'transaction_form_sheet.dart';
import 'widgets/swipeable_transaction_row.dart';
import 'widgets/transaction_filter_sheet.dart';

/// Tab 2: Transaksi (`05 · Transaksi`, `06 · Aksi geser`, `15 · Transaksi kosong`,
/// `16 · Memuat`, `17 · Gagal memuat`, `18 · Dihapus — Urungkan`, `19 · Rubber-band`).
class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();

  DeletedTransactionBackup? _undoBackup;
  Timer? _undoTimer;

  @override
  void dispose() {
    _undoTimer?.cancel();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _onRefresh() async {
    await ref.read(supabaseSyncServiceProvider).syncOnLoginOrRefresh();
    ref.invalidate(filteredTransactionsProvider);
    await ref.read(filteredTransactionsProvider.future);
  }

  Future<void> _handleDelete(EnrichedTransaction item) async {
    final backup = await ref
        .read(financeRepositoryProvider)
        .deleteTransaction(item.transaction.id);
    if (backup != null && mounted) {
      _undoTimer?.cancel();
      setState(() => _undoBackup = backup);
      _undoTimer = Timer(const Duration(seconds: 6), () {
        if (mounted) setState(() => _undoBackup = null);
      });
    }
  }

  Future<void> _handleUndo() async {
    final backup = _undoBackup;
    if (backup == null) return;
    _undoTimer?.cancel();
    setState(() => _undoBackup = null);
    HapticFeedback.lightImpact();
    await ref.read(financeRepositoryProvider).restoreTransaction(backup);
  }

  Future<void> _openFilterSheet(TransactionFilter currentFilter) async {
    final updated = await TransactionFilterSheet.show(
      context,
      ref,
      currentFilter: currentFilter,
    );
    if (updated != null && mounted) {
      ref.read(transactionFilterProvider.notifier).applyFilter(updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final filter = ref.watch(transactionFilterProvider);
    final isBalanceHidden = ref.watch(isBalanceHiddenProvider);
    final listAsync = ref.watch(filteredTransactionsProvider);

    final scrollPhysics = PlatformInfo.isIOS
        ? const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics())
        : const AlwaysScrollableScrollPhysics();

    Widget scrollView = CustomScrollView(
      controller: _scrollController,
      physics: scrollPhysics,
      slivers: [
        if (PlatformInfo.isIOS)
          CupertinoSliverRefreshControl(onRefresh: _onRefresh),
        CollapsingLargeHeader(
          largeTitle: context.tr('Transaksi', 'Transactions'),
        ),
        // Search Bar & Quick Filter Chips (`6:3132`, `6:3142`)
        SliverPadding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screenPadding,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              children: [
                _SearchBarField(
                  controller: _searchController,
                  onChanged: (q) {
                    ref
                        .read(transactionFilterProvider.notifier)
                        .setSearchQuery(q);
                  },
                  onClear: () {
                    _searchController.clear();
                    ref
                        .read(transactionFilterProvider.notifier)
                        .setSearchQuery('');
                  },
                ),
                const SizedBox(height: 12),
                _QuickFilterChipsRow(
                  filter: filter,
                  onSelectType: (type) {
                    HapticFeedback.selectionClick();
                    ref
                        .read(transactionFilterProvider.notifier)
                        .setQuickType(type);
                  },
                  onOpenFilterSheet: () => _openFilterSheet(filter),
                ),
                const SizedBox(height: 14),
              ],
            ),
          ),
        ),
        ...listAsync.when<List<Widget>>(
          loading: () => [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                4,
                AppSpacing.screenPadding,
                AppSpacing.bottomScrollClearance,
              ),
              sliver: const SliverToBoxAdapter(child: _TransactionsSkeleton()),
            ),
          ],
          error: (err, _) => [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screenPadding,
                24,
                AppSpacing.screenPadding,
                AppSpacing.bottomScrollClearance,
              ),
              sliver: SliverToBoxAdapter(
                child: _TransactionsErrorState(onRetry: _onRefresh),
              ),
            ),
          ],
          data: (viewData) {
            if (viewData.groups.isEmpty) {
              return [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenPadding,
                    28,
                    AppSpacing.screenPadding,
                    AppSpacing.bottomScrollClearance,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: _TransactionsEmptyState(
                      hasActiveFilter: filter.hasAnyFilter,
                      onClearFilter: () {
                        _searchController.clear();
                        ref
                            .read(transactionFilterProvider.notifier)
                            .resetAll();
                      },
                      onAddTransaction: () async {
                        await TransactionFormSheet.show(context, ref);
                      },
                    ),
                  ),
                ),
              ];
            }

            return [
              // Period Summary Strip (`6:3151`)
              SliverPadding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screenPadding,
                ),
                sliver: SliverToBoxAdapter(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppSpacing.brCompact,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                viewData.periodLabel,
                                style: AppTypography.footnote.copyWith(
                                  color: c.muted,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${viewData.totalCount} ${context.tr('transaksi', 'transactions')}',
                                style: AppTypography.bodyEmphasized.copyWith(
                                  color: c.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          CurrencyFormatter.formatRupiah(
                            viewData.netOrFilteredTotal,
                            showPlus: viewData.netOrFilteredTotal > 0,
                            hidden: isBalanceHidden,
                          ),
                          style: AppTypography.subheadline.tabular.copyWith(
                            color: viewData.netOrFilteredTotal >= 0
                                ? c.income
                                : c.expense,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 8)),
              // Sticky Day Groups (`6:3155`, `6:3159`)
              for (final group in viewData.groups)
                SliverMainAxisGroup(
                  slivers: [
                    SliverPersistentHeader(
                      pinned: true,
                      delegate: _StickyDayHeaderDelegate(
                        title: DateFormatter.formatDayHeader(group.day),
                        backgroundColor: c.background,
                        textColor: c.muted,
                      ),
                    ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenPadding,
                        0,
                        AppSpacing.screenPadding,
                        16,
                      ),
                      sliver: SliverToBoxAdapter(
                        child: Container(
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: AppSpacing.brCard,
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              for (var i = 0; i < group.items.length; i++) ...[
                                if (i > 0)
                                  Divider(
                                    height: 1,
                                    indent: 16,
                                    endIndent: 16,
                                    color: c.divider,
                                  ),
                                SwipeableTransactionRow(
                                  key: ValueKey(group.items[i].transaction.id),
                                  item: group.items[i],
                                  isBalanceHidden: isBalanceHidden,
                                  onTap: () => context.push(
                                    '/transactions/${group.items[i].transaction.id}',
                                  ),
                                  onEdit: () async {
                                    await TransactionFormSheet.show(
                                      context,
                                      ref,
                                      editingTransaction: group.items[i],
                                    );
                                  },
                                  onDelete: () =>
                                      _handleDelete(group.items[i]),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSpacing.bottomScrollClearance),
              ),
            ];
          },
        ),
      ],
    );

    if (!PlatformInfo.isIOS) {
      scrollView = RefreshIndicator(
        color: c.brand,
        onRefresh: _onRefresh,
        child: scrollView,
      );
    }

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final undoBottom = PlatformInfo.isIOS26OrHigher()
        ? (bottomSafe + 140.0)
        : 88.0;

    return ColoredBox(
      color: c.background,
      child: Stack(
        children: [
          Positioned.fill(child: scrollView),
          // Floating Undo Pill (`18 · Dihapus — Urungkan` `6:6062`)
          if (_undoBackup != null)
            Positioned(
              left: AppSpacing.screenPadding,
              right: 92,
              bottom: undoBottom,
              child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: c.ink,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.16),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('Transaksi dihapus', 'Transaction deleted'),
                        style: AppTypography.subheadline.copyWith(
                          color: c.surface,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: _handleUndo,
                      child: Text(
                        context.tr('Urungkan', 'Undo'),
                        style: AppTypography.subheadlineEmphasized.copyWith(
                          color: c.lime,
                        ),
                      ),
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

class _SearchBarField extends StatelessWidget {
  const _SearchBarField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.softAccent.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Row(
        children: [
          Icon(
            PlatformInfo.isIOS ? CupertinoIcons.search : Icons.search_rounded,
            size: 20,
            color: c.muted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: CupertinoTextField.borderless(
              controller: controller,
              placeholder: context.tr('Cari transaksi', 'Search transactions'),
              placeholderStyle: AppTypography.body.copyWith(color: c.muted),
              style: AppTypography.body.copyWith(color: c.ink),
              padding: EdgeInsets.zero,
              onChanged: onChanged,
            ),
          ),
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, val, _) {
              if (val.text.isEmpty) return const SizedBox.shrink();
              return GestureDetector(
                onTap: onClear,
                child: Icon(
                  CupertinoIcons.clear_circled_solid,
                  size: 18,
                  color: c.muted,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickFilterChipsRow extends StatelessWidget {
  const _QuickFilterChipsRow({
    required this.filter,
    required this.onSelectType,
    required this.onOpenFilterSheet,
  });

  final TransactionFilter filter;
  final ValueChanged<QuickTransactionFilter> onSelectType;
  final VoidCallback onOpenFilterSheet;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final badgeCount = filter.activeAdvancedCount;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final entry in [
            (QuickTransactionFilter.all, context.tr('Semua', 'All')),
            (QuickTransactionFilter.income, context.tr('Masuk', 'Income')),
            (QuickTransactionFilter.expense, context.tr('Keluar', 'Expense')),
          ]) ...[
            if (entry.$1 != QuickTransactionFilter.all)
              const SizedBox(width: 8),
            GestureDetector(
              onTap: () => onSelectType(entry.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: filter.quickType == entry.$1 ? c.brand : c.surface,
                  borderRadius: AppSpacing.brChip,
                ),
                child: Text(
                  entry.$2,
                  style: AppTypography.footnote.copyWith(
                    color: filter.quickType == entry.$1 ? Colors.white : c.ink,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          GestureDetector(
            onTap: onOpenFilterSheet,
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: badgeCount > 0 ? c.brandSoft : c.surface,
                borderRadius: AppSpacing.brChip,
              ),
              child: Row(
                children: [
                  Icon(
                    AdaptiveIcons.resolve('slider.horizontal.3'),
                    size: 16,
                    color: badgeCount > 0 ? c.brand : c.ink,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    badgeCount > 0 ? 'Filter ($badgeCount)' : 'Filter',
                    style: AppTypography.footnote.copyWith(
                      color: badgeCount > 0 ? c.brand : c.ink,
                    ),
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

class _StickyDayHeaderDelegate extends SliverPersistentHeaderDelegate {
  const _StickyDayHeaderDelegate({
    required this.title,
    required this.backgroundColor,
    required this.textColor,
  });

  final String title;
  final Color backgroundColor;
  final Color textColor;

  @override
  double get minExtent => 34;

  @override
  double get maxExtent => 34;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      color: backgroundColor.withValues(alpha: 0.96),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screenPadding),
      alignment: Alignment.centerLeft,
      child: Text(
        title,
        style: AppTypography.footnote.copyWith(color: textColor),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _StickyDayHeaderDelegate oldDelegate) {
    return oldDelegate.title != title ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.textColor != textColor;
  }
}

/// Figma `15 · Transaksi kosong` (`6:2508`)
class _TransactionsEmptyState extends StatelessWidget {
  const _TransactionsEmptyState({
    required this.hasActiveFilter,
    required this.onClearFilter,
    required this.onAddTransaction,
  });

  final bool hasActiveFilter;
  final VoidCallback onClearFilter;
  final VoidCallback onAddTransaction;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        const SizedBox(height: 36),
        Icon(
          AdaptiveIcons.resolve('wallet.pass'),
          size: 56,
          color: c.ink,
        ),
        const SizedBox(height: 20),
        Text(
          hasActiveFilter
              ? context.tr(
                  'Tidak ada transaksi yang cocok',
                  'No matching transactions',
                )
              : context.tr(
                  'Mulai cerita keuanganmu',
                  'Start your financial story',
                ),
          textAlign: TextAlign.center,
          style: AppTypography.title3.copyWith(color: c.ink),
        ),
        const SizedBox(height: 8),
        Text(
          hasActiveFilter
              ? context.tr(
                  'Coba ubah kata kunci pencarian atau atur ulang filter.',
                  'Try changing your search keyword or resetting the filters.',
                )
              : context.tr(
                  'Catat transaksi pertamamu\nhari ini.',
                  'Record your first transaction\ntoday.',
                ),
          textAlign: TextAlign.center,
          style: AppTypography.body.copyWith(color: c.muted),
        ),
        const SizedBox(height: 36),
        SizedBox(
          width: 253,
          height: 50,
          child: AdaptiveButton(
            onPressed: hasActiveFilter ? onClearFilter : onAddTransaction,
            label: hasActiveFilter
                ? context.tr('Reset filter', 'Reset filters')
                : context.tr('Tambah transaksi', 'Add transaction'),
            color: c.brand,
            textColor: Colors.white,
            borderRadius: BorderRadius.circular(25),
          ),
        ),
      ],
    );
  }
}

/// Figma `16 · Memuat` (`6:2509`)
class _TransactionsSkeleton extends StatelessWidget {
  const _TransactionsSkeleton();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          context.tr('Memuat transaksi…', 'Loading transactions…'),
          style: AppTypography.caption.copyWith(color: c.muted),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < 5; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Container(
            height: 72,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppSpacing.brCard,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        width: 155,
                        height: 12,
                        decoration: BoxDecoration(
                          color: c.surfaceSecondary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      Container(
                        width: 109,
                        height: 9,
                        decoration: BoxDecoration(
                          color: c.surfaceSecondary,
                          borderRadius: BorderRadius.circular(5),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 84,
                  height: 13,
                  decoration: BoxDecoration(
                    color: c.surfaceSecondary,
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// Figma `17 · Gagal memuat` (`6:2510`)
class _TransactionsErrorState extends StatelessWidget {
  const _TransactionsErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      children: [
        const SizedBox(height: 36),
        Icon(Icons.wifi_off_rounded, size: 52, color: c.muted),
        const SizedBox(height: 18),
        Text(
          context.tr('Gagal memuat transaksi', 'Failed to load transactions'),
          style: AppTypography.title3.copyWith(color: c.ink),
        ),
        const SizedBox(height: 8),
        Text(
          context.tr(
            'Periksa penyimpanan perangkat lalu coba muat ulang.',
            'Check your device storage and try reloading.',
          ),
          textAlign: TextAlign.center,
          style: AppTypography.subheadline.copyWith(color: c.muted),
        ),
        const SizedBox(height: 32),
        SizedBox(
          width: 253,
          height: 50,
          child: AdaptiveButton(
            onPressed: onRetry,
            label: context.tr('Coba lagi', 'Try again'),
            color: c.brand,
            textColor: Colors.white,
            borderRadius: BorderRadius.circular(25),
          ),
        ),
      ],
    );
  }
}
