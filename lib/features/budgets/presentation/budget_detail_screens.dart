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
import '../../../../core/utils/guest_guard.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/finance_models.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/modal_sheet_helper.dart';
import 'budgets_screen.dart';
import '../../../shared/widgets/zetrax_toast.dart';

// ═══════════════════════════════════════════════════════════════════════════════
// 1. DETAIL ANGGARAN (Budget Detail Screen)
// ═══════════════════════════════════════════════════════════════════════════════

class BudgetDetailScreen extends ConsumerWidget {
  const BudgetDetailScreen({super.key, required this.budgetId});

  final String budgetId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isHidden = ref.watch(isBalanceHiddenProvider);
    final budgets =
        ref.watch(budgetProgressProvider).asData?.value ??
            const <BudgetProgressItem>[];
    final item = budgets.where((b) => b.budget.id == budgetId).firstOrNull;
    final expenseCategories =
        ref.watch(categoriesByTypeProvider('expense')).asData?.value ??
            const <Category>[];
    final txView = ref.watch(filteredTransactionsProvider).asData?.value;

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    if (item == null) {
      return AdaptiveScaffold(
        backgroundColor: c.background,
        appBar: AdaptiveAppBar(
          title: context.tr('Detail Anggaran', 'Budget Details'),
          useNativeToolbar: true,
        ),
        body: Center(
          child: Text(
            context.tr('Anggaran tidak ditemukan', 'Budget not found'),
            style: AppTypography.body.copyWith(color: c.muted),
          ),
        ),
      );
    }

    final catName = context.categoryLabel(item.category.name);
    final pct = (item.ratio * 100).round();
    final remaining = item.budget.limitAmount - item.spentAmount;
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final daysLeft = (daysInMonth - now.day + 1).clamp(1, 31);
    final safeDaily = remaining > 0 ? (remaining / daysLeft).round() : 0;

    final heroColor = item.isOverBudget
        ? c.expense
        : (item.isNearLimit ? c.warning : c.brand);
    final statusText = item.isOverBudget
        ? context.tr('Melebihi batas', 'Over budget')
        : (item.isNearLimit
            ? context.tr('Hampir mencapai batas', 'Near limit')
            : context.tr('Masih aman', 'On track'));

    final categoryTxs = <EnrichedTransaction>[];
    if (txView != null) {
      for (final g in txView.groups) {
        for (final tx in g.items) {
          if (tx.isExpense && tx.transaction.categoryId == item.category.id) {
            categoryTxs.add(tx);
          }
        }
      }
    }

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Detail Anggaran', 'Budget Details'),
        useNativeToolbar: true,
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
          // Solid Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: heroColor,
              borderRadius: AppSpacing.brHero,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        AdaptiveIcons.resolve(item.category.iconSymbol),
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            catName,
                            style: AppTypography.title3.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            DateFormatter.formatMonthYear(now),
                            style: AppTypography.caption.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        statusText,
                        style: AppTypography.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  CurrencyFormatter.formatRupiah(
                    item.spentAmount,
                    hidden: isHidden,
                  ),
                  style: AppTypography.largeTitle.tabular.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${context.tr('dari batas', 'of limit')} ${CurrencyFormatter.formatRupiah(item.budget.limitAmount, hidden: isHidden)} ($pct%)',
                  style: AppTypography.footnote.tabular.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: item.ratio.clamp(0.0, 1.0),
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Summary Metrics Row
          Row(
            children: [
              Expanded(
                child: _DetailStatTile(
                  label: remaining >= 0
                      ? context.tr('Sisa anggaran', 'Remaining')
                      : context.tr('Kelebihan', 'Exceeded by'),
                  value: CurrencyFormatter.formatRupiah(
                    remaining.abs(),
                    hidden: isHidden,
                  ),
                  valueColor: remaining >= 0 ? c.income : c.expense,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DetailStatTile(
                  label: context.tr('Batas aman / hari', 'Safe daily spend'),
                  value: CurrencyFormatter.formatRupiah(
                    safeDaily,
                    hidden: isHidden,
                  ),
                  valueColor: c.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),

          // Category Transactions This Month
          Text(
            '${context.tr('Transaksi kategori ini', 'Transactions in this category')} (${categoryTxs.length})',
            style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
          ),
          const SizedBox(height: 10),
          if (categoryTxs.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: AppSpacing.brCard,
              ),
              child: Text(
                context.tr(
                  'Belum ada pengeluaran untuk kategori $catName bulan ini.',
                  'No expenses recorded for $catName this month yet.',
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
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (var i = 0; i < categoryTxs.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 16,
                        endIndent: 16,
                        color: c.divider,
                      ),
                    InkWell(
                      onTap: () => context.push(
                        '/transactions/${categoryTxs[i].transaction.id}',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 13,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    categoryTxs[i].transaction.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.body.copyWith(
                                      color: c.ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${categoryTxs[i].wallet.name} \u2022 ${DateFormatter.formatShortDate(categoryTxs[i].transaction.occurredAt)}',
                                    style: AppTypography.caption.copyWith(
                                      color: c.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              CurrencyFormatter.formatRupiah(
                                categoryTxs[i].transaction.amount,
                                forceMinus: true,
                                hidden: isHidden,
                              ),
                              style: AppTypography.subheadlineEmphasized.tabular
                                  .copyWith(color: c.expense),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: 24),

          // Actions
          _DetailActionButton(
            label: context.tr('Edit Batas Anggaran', 'Edit Budget Limit'),
            backgroundColor: c.brand,
            textColor: Colors.white,
            onTap: () async {
              if (!requireLoginForFeature(
                context,
                ref,
                featureName: context.tr('Anggaran', 'Budgets'),
              )) {
                return;
              }
              var cats = expenseCategories;
              if (cats.isEmpty) {
                cats = await ref
                    .read(financeRepositoryProvider)
                    .watchCategories(type: 'expense')
                    .first;
              }
              if (!context.mounted) return;
              final saved = await showZetraxModalSheet<bool>(
                context: context,
                ref: ref,
                builder: (_) => UpsertBudgetSheet(
                  categories: cats,
                  editingItem: item,
                ),
              );
              if (saved == true && context.mounted) {
                ZetraxToast.show(
                  context,
                  message: context.tr(
                    'Anggaran berhasil diperbarui',
                    'Budget updated',
                  ),
                  type: ZetraxToastType.success,
                );
              }
            },
          ),
          const SizedBox(height: 10),
          _DetailActionButton(
            label: context.tr('Hapus Anggaran', 'Delete Budget'),
            backgroundColor: c.surface,
            textColor: c.expense,
            onTap: () {
              AdaptiveAlertDialog.show(
                context: context,
                title: context.tr(
                  'Hapus Anggaran $catName?',
                  'Delete $catName Budget?',
                ),
                message: context.tr(
                  'Batas pengeluaran bulanan untuk kategori ini akan dihapus.',
                  'The monthly spending limit for this category will be removed.',
                ),
                actions: [
                  AlertAction(
                    title: context.tr('Batal', 'Cancel'),
                    style: AlertActionStyle.cancel,
                    onPressed: () {},
                  ),
                  AlertAction(
                    title: context.tr('Hapus', 'Delete'),
                    style: AlertActionStyle.destructive,
                    onPressed: () async {
                      await ref
                          .read(financeRepositoryProvider)
                          .deleteBudget(item.budget.id);
                      HapticFeedback.mediumImpact();
                      if (context.mounted) context.pop();
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 2. DETAIL TARGET TABUNGAN (Saving Goal Detail Screen)
// ═══════════════════════════════════════════════════════════════════════════════

class SavingGoalDetailScreen extends ConsumerWidget {
  const SavingGoalDetailScreen({super.key, required this.goalId});

  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isHidden = ref.watch(isBalanceHiddenProvider);
    final goals =
        ref.watch(savingGoalsProvider).asData?.value ?? const <SavingGoal>[];
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final goal = goals.where((g) => g.id == goalId).firstOrNull;

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    if (goal == null) {
      return AdaptiveScaffold(
        backgroundColor: c.background,
        appBar: AdaptiveAppBar(
          title: context.tr('Detail Target', 'Goal Details'),
          useNativeToolbar: true,
        ),
        body: Center(
          child: Text(
            context.tr('Target tabungan tidak ditemukan', 'Saving goal not found'),
            style: AppTypography.body.copyWith(color: c.muted),
          ),
        ),
      );
    }

    final ratio = goal.targetAmount <= 0
        ? 0.0
        : (goal.currentAmount / goal.targetAmount).clamp(0.0, 1.0);
    final pct = (ratio * 100).round();
    final remaining = (goal.targetAmount - goal.currentAmount).clamp(
      0,
      goal.targetAmount,
    );
    final isCompleted = remaining == 0 && goal.targetAmount > 0;
    final daysLeft = goal.deadline?.difference(DateTime.now()).inDays;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Detail Target', 'Goal Details'),
        useNativeToolbar: true,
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
          // Solid Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isCompleted ? c.income : c.brand,
              borderRadius: AppSpacing.brHero,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        AdaptiveIcons.resolve(goal.iconSymbol),
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            goal.name,
                            style: AppTypography.title3.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          if (goal.deadline != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${context.tr('Tenggat', 'Deadline')}: ${DateFormatter.formatShortDate(goal.deadline!)}',
                              style: AppTypography.caption.copyWith(
                                color: Colors.white.withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        '$pct%',
                        style: AppTypography.footnoteEmphasized.tabular
                            .copyWith(color: Colors.white),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  CurrencyFormatter.formatRupiah(
                    goal.currentAmount,
                    hidden: isHidden,
                  ),
                  style: AppTypography.largeTitle.tabular.copyWith(
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${context.tr('terkumpul dari', 'saved of')} ${CurrencyFormatter.formatRupiah(goal.targetAmount, hidden: isHidden)}',
                  style: AppTypography.footnote.tabular.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: ratio,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Stat Tiles
          Row(
            children: [
              Expanded(
                child: _DetailStatTile(
                  label: context.tr('Kekurangan', 'Remaining'),
                  value: CurrencyFormatter.formatRupiah(
                    remaining,
                    hidden: isHidden,
                  ),
                  valueColor: isCompleted ? c.income : c.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DetailStatTile(
                  label: context.tr('Sisa waktu', 'Time left'),
                  value: daysLeft == null
                      ? '-'
                      : (daysLeft <= 0
                          ? context.tr('Hari ini', 'Today')
                          : '$daysLeft ${context.tr('hari', 'days')}'),
                  valueColor: c.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Primary CTA: Setor Dana
          _DetailActionButton(
            label: context.tr('Setor Dana ke Target', 'Deposit to Goal'),
            icon: CupertinoIcons.plus_circle_fill,
            backgroundColor: c.brand,
            textColor: Colors.white,
            onTap: () async {
              if (!requireLoginForFeature(
                context,
                ref,
                featureName: context.tr('Target Tabungan', 'Saving Goals'),
              )) {
                return;
              }
              if (wallets.isEmpty) {
                ZetraxToast.show(
                  context,
                  message: context.tr(
                    'Buat dompet terlebih dahulu di tab Dompet.',
                    'Create a wallet first in the Wallets tab.',
                  ),
                  type: ZetraxToastType.warning,
                );
                return;
              }
              final result =
                  await showZetraxModalSheet<({int amount, String walletId})>(
                context: context,
                ref: ref,
                builder: (_) => DepositGoalSheet(goal: goal, wallets: wallets),
              );
              if (result == null || !context.mounted) return;
              await ref.read(financeRepositoryProvider).depositToGoal(
                    goalId: goal.id,
                    amount: result.amount,
                    walletId: result.walletId,
                  );
              HapticFeedback.mediumImpact();
              if (context.mounted) {
                ZetraxToast.show(
                  context,
                  message: context.tr(
                    'Setoran ${CurrencyFormatter.formatRupiah(result.amount)} berhasil dicatat',
                    'Deposit of ${CurrencyFormatter.formatRupiah(result.amount)} recorded',
                  ),
                  type: ZetraxToastType.success,
                );
              }
            },
          ),
          const SizedBox(height: 10),
          _DetailActionButton(
            label: context.tr('Edit Target Tabungan', 'Edit Saving Goal'),
            backgroundColor: c.surface,
            textColor: c.brand,
            onTap: () async {
              final saved = await showZetraxModalSheet<bool>(
                context: context,
                ref: ref,
                builder: (_) => GoalFormSheet(editingGoal: goal),
              );
              if (saved == true && context.mounted) {
                ZetraxToast.show(
                  context,
                  message: context.tr(
                    'Target tabungan diperbarui',
                    'Saving goal updated',
                  ),
                  type: ZetraxToastType.success,
                );
              }
            },
          ),
          const SizedBox(height: 10),
          _DetailActionButton(
            label: context.tr('Hapus Target', 'Delete Goal'),
            backgroundColor: c.surface,
            textColor: c.expense,
            onTap: () {
              AdaptiveAlertDialog.show(
                context: context,
                title: context.tr(
                  'Hapus Target "${goal.name}"?',
                  'Delete Goal "${goal.name}"?',
                ),
                message: context.tr(
                  'Progres target tabungan ini akan dihapus dari daftar.',
                  'This saving goal progress will be removed.',
                ),
                actions: [
                  AlertAction(
                    title: context.tr('Batal', 'Cancel'),
                    style: AlertActionStyle.cancel,
                    onPressed: () {},
                  ),
                  AlertAction(
                    title: context.tr('Hapus', 'Delete'),
                    style: AlertActionStyle.destructive,
                    onPressed: () async {
                      await ref
                          .read(financeRepositoryProvider)
                          .deleteSavingGoal(goal.id);
                      HapticFeedback.mediumImpact();
                      if (context.mounted) context.pop();
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// 3. DETAIL CICILAN (Installment Detail Screen)
// ═══════════════════════════════════════════════════════════════════════════════

class InstallmentDetailScreen extends ConsumerWidget {
  const InstallmentDetailScreen({super.key, required this.installmentId});

  final String installmentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final isHidden = ref.watch(isBalanceHiddenProvider);
    final installments =
        ref.watch(installmentsProvider).asData?.value ?? const <Installment>[];
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final inst =
        installments.where((i) => i.id == installmentId).firstOrNull;

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    if (inst == null) {
      return AdaptiveScaffold(
        backgroundColor: c.background,
        appBar: AdaptiveAppBar(
          title: context.tr('Detail Cicilan', 'Installment Details'),
          useNativeToolbar: true,
        ),
        body: Center(
          child: Text(
            context.tr('Cicilan tidak ditemukan', 'Installment not found'),
            style: AppTypography.body.copyWith(color: c.muted),
          ),
        ),
      );
    }

    final isArchived = inst.status == 'archived';
    final isPaidOff = inst.paidTenor >= inst.totalTenor;
    final remainingTenor =
        (inst.totalTenor - inst.paidTenor).clamp(0, inst.totalTenor);
    final remainingTotal = remainingTenor * inst.monthlyAmount;
    final progress = inst.totalTenor <= 0
        ? 0.0
        : (inst.paidTenor / inst.totalTenor).clamp(0.0, 1.0);
    final pct = (progress * 100).round();
    final linkedWallet = inst.walletId != null
        ? wallets.where((w) => w.id == inst.walletId).firstOrNull
        : null;

    final statusLabel = isPaidOff
        ? context.tr('Lunas', 'Paid off')
        : (isArchived
            ? context.tr('Diarsipkan', 'Archived')
            : '${inst.paidTenor} ${context.tr('dari', 'of')} ${inst.totalTenor}');

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Detail Cicilan', 'Installment Details'),
        useNativeToolbar: true,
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
          // Solid Hero Card
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: isPaidOff ? c.income : c.brand,
              borderRadius: AppSpacing.brHero,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        inst.name,
                        style: AppTypography.title2.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: AppSpacing.brPill,
                      ),
                      child: Text(
                        statusLabel,
                        style: AppTypography.caption.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  '${CurrencyFormatter.formatRupiah(inst.monthlyAmount, hidden: isHidden)} / ${context.tr('bulan', 'month')}',
                  style: AppTypography.largeTitle.tabular.copyWith(
                    color: Colors.white,
                    fontSize: 26,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${context.tr('Jatuh tempo setiap tanggal', 'Due every day')} ${inst.dueDay} \u2022 $pct%',
                  style: AppTypography.footnote.copyWith(
                    color: Colors.white.withValues(alpha: 0.88),
                  ),
                ),
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    minHeight: 8,
                    value: progress,
                    backgroundColor: Colors.white.withValues(alpha: 0.25),
                    valueColor: const AlwaysStoppedAnimation<Color>(
                      Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Stats Row
          Row(
            children: [
              Expanded(
                child: _DetailStatTile(
                  label: context.tr('Sisa tagihan', 'Remaining total'),
                  value: CurrencyFormatter.formatRupiah(
                    remainingTotal,
                    hidden: isHidden,
                  ),
                  valueColor: isPaidOff ? c.income : c.ink,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _DetailStatTile(
                  label: context.tr('Dompet utama', 'Linked wallet'),
                  value: linkedWallet?.name ??
                      context.tr('Pilih saat bayar', 'Select on pay'),
                  valueColor: c.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Tenor Schedule Visual Checklist
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: AppSpacing.brCard,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Progres Tenor', 'Tenor Progress'),
                  style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                    '${inst.paidTenor} lunas \u2022 $remainingTenor tenor tersisa',
                    '${inst.paidTenor} paid \u2022 $remainingTenor tenors remaining',
                  ),
                  style: AppTypography.caption.copyWith(color: c.muted),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var t = 1; t <= inst.totalTenor.clamp(1, 36); t++)
                      Container(
                        width: 40,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: t <= inst.paidTenor
                              ? c.brand
                              : (t == inst.paidTenor + 1
                                  ? c.brandSoft
                                  : c.surfaceSecondary),
                          borderRadius: BorderRadius.circular(10),
                          border: t == inst.paidTenor + 1
                              ? Border.all(color: c.brand, width: 1.4)
                              : null,
                        ),
                        child: t <= inst.paidTenor
                            ? const Icon(
                                CupertinoIcons.checkmark_alt,
                                size: 16,
                                color: Colors.white,
                              )
                            : Text(
                                '$t',
                                style: AppTypography.caption.tabular.copyWith(
                                  color: t == inst.paidTenor + 1
                                      ? c.brand
                                      : c.muted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Primary CTA: Bayar Cicilan
          if (!isPaidOff && !isArchived) ...[
            _DetailActionButton(
              label: context.tr(
                'Bayar Cicilan Sekarang',
                'Pay Installment Now',
              ),
              icon: CupertinoIcons.checkmark_circle_fill,
              backgroundColor: c.brand,
              textColor: Colors.white,
              onTap: () async {
                if (!requireLoginForFeature(
                  context,
                  ref,
                  featureName: context.tr('Cicilan', 'Installments'),
                )) {
                  return;
                }
                if (wallets.isEmpty) {
                  ZetraxToast.show(
                    context,
                    message: context.tr(
                      'Buat dompet terlebih dahulu di tab Dompet.',
                      'Create a wallet first in the Wallets tab.',
                    ),
                    type: ZetraxToastType.warning,
                  );
                  return;
                }
                final selectedWallet = await showZetraxModalSheet<Wallet>(
                  context: context,
                  ref: ref,
                  builder: (_) => PayInstallmentWalletSheet(
                    installment: inst,
                    wallets: wallets,
                  ),
                );
                if (selectedWallet == null || !context.mounted) return;
                if (inst.monthlyAmount > selectedWallet.currentBalance) {
                  HapticFeedback.heavyImpact();
                  ZetraxToast.show(
                    context,
                    message: context.tr(
                      'Saldo tidak cukup. Saldo ${selectedWallet.name} saat ini ${CurrencyFormatter.formatRupiah(selectedWallet.currentBalance)}.',
                      'Insufficient balance. ${selectedWallet.name} current balance is ${CurrencyFormatter.formatRupiah(selectedWallet.currentBalance)}.',
                    ),
                    type: ZetraxToastType.error,
                  );
                  return;
                }
                await ref.read(financeRepositoryProvider).payInstallment(
                      installmentId: inst.id,
                      walletId: selectedWallet.id,
                    );
                HapticFeedback.mediumImpact();
                if (context.mounted) {
                  ZetraxToast.show(
                    context,
                    message: context.tr(
                      'Cicilan ${inst.name} dibayar dari ${selectedWallet.name}',
                      'Installment ${inst.name} paid from ${selectedWallet.name}',
                    ),
                    type: ZetraxToastType.success,
                  );
                }
              },
            ),
            const SizedBox(height: 10),
          ],

          _DetailActionButton(
            label: context.tr('Edit Cicilan', 'Edit Installment'),
            backgroundColor: c.surface,
            textColor: c.brand,
            onTap: () async {
              final saved = await showZetraxModalSheet<bool>(
                context: context,
                ref: ref,
                builder: (_) => InstallmentFormSheet(
                  wallets: wallets,
                  editingInstallment: inst,
                ),
              );
              if (saved == true && context.mounted) {
                ZetraxToast.show(
                  context,
                  message: context.tr(
                    'Cicilan berhasil diperbarui',
                    'Installment updated',
                  ),
                  type: ZetraxToastType.success,
                );
              }
            },
          ),
          const SizedBox(height: 10),
          _DetailActionButton(
            label: isArchived
                ? context.tr('Pulihkan dari Arsip', 'Restore from Archive')
                : context.tr('Arsipkan Cicilan', 'Archive Installment'),
            backgroundColor: c.surface,
            textColor: c.warning,
            onTap: () async {
              await ref
                  .read(financeRepositoryProvider)
                  .archiveInstallment(inst.id, archived: !isArchived);
              HapticFeedback.selectionClick();
              if (context.mounted) {
                ZetraxToast.show(
                  context,
                  message: !isArchived
                      ? context.tr(
                          'Cicilan "${inst.name}" diarsipkan',
                          'Installment "${inst.name}" archived',
                        )
                      : context.tr(
                          'Cicilan "${inst.name}" dipulihkan',
                          'Installment "${inst.name}" restored',
                        ),
                  type: ZetraxToastType.info,
                );
              }
            },
          ),
          const SizedBox(height: 10),
          _DetailActionButton(
            label: context.tr('Hapus Cicilan', 'Delete Installment'),
            backgroundColor: c.surface,
            textColor: c.expense,
            onTap: () {
              AdaptiveAlertDialog.show(
                context: context,
                title: context.tr(
                  'Hapus Cicilan "${inst.name}"?',
                  'Delete Installment "${inst.name}"?',
                ),
                message: context.tr(
                  'Jadwal cicilan beserta riwayat pembayarannya akan dihapus.',
                  'This installment schedule and payment history will be deleted.',
                ),
                actions: [
                  AlertAction(
                    title: context.tr('Batal', 'Cancel'),
                    style: AlertActionStyle.cancel,
                    onPressed: () {},
                  ),
                  AlertAction(
                    title: context.tr('Hapus', 'Delete'),
                    style: AlertActionStyle.destructive,
                    onPressed: () async {
                      await ref
                          .read(financeRepositoryProvider)
                          .deleteInstallment(inst.id);
                      HapticFeedback.mediumImpact();
                      if (context.mounted) context.pop();
                    },
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

// ── Shared Detail Helpers ─────────────────────────────────────────────────────

class _DetailStatTile extends StatelessWidget {
  const _DetailStatTile({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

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
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.caption.copyWith(color: c.muted),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.bodyEmphasized.tabular.copyWith(
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailActionButton extends StatelessWidget {
  const _DetailActionButton({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InteractiveTapScale(
      onTap: onTap,
      child: Container(
        height: 50,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(25),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: textColor),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: AppTypography.bodyEmphasized.copyWith(color: textColor),
            ),
          ],
        ),
      ),
    );
  }
}
