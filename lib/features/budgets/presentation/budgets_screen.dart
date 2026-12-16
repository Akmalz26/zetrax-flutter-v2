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
import '../../../../core/utils/currency_input_formatter.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/guest_guard.dart';
import '../../../../data/local/app_database.dart';
import '../../../../data/models/finance_models.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/collapsing_large_header.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/modal_sheet_helper.dart';
import '../../../../shared/widgets/swipe_action_card.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Tab 3: Anggaran, Target Tabungan & Cicilan (`PRD.md` §6.4, §6.8, §6.9).
class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  final ScrollController _scrollController = ScrollController();
  int _subTabIndex = 0; // 0: Anggaran, 1: Target, 2: Cicilan

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // ── 1. ANGGARAN CRUD ──────────────────────────────────────────────────────

  Future<void> _showUpsertBudgetSheet(
    List<Category> expenseCategories, {
    BudgetProgressItem? editingItem,
  }) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Anggaran')) return;

    var cats = expenseCategories;
    if (cats.isEmpty) {
      cats = await ref
          .read(financeRepositoryProvider)
          .watchCategories(type: 'expense')
          .first;
    }
    if (!mounted) return;
    if (cats.isEmpty) {
      ZetraxToast.show(
        context,
        message: 'Kategori pengeluaran belum tersedia.',
        type: ZetraxToastType.warning,
      );
      return;
    }

    final saved = await showZetraxModalSheet<bool>(
      context: context,
      ref: ref,
      builder: (_) => UpsertBudgetSheet(
        categories: cats,
        editingItem: editingItem,
      ),
    );
    if (saved == true && mounted) {
      ZetraxToast.show(
        context,
        message: editingItem != null
            ? context.tr('Anggaran berhasil diperbarui', 'Budget updated')
            : context.tr(
                'Anggaran bulanan berhasil disimpan',
                'Monthly budget saved',
              ),
        type: ZetraxToastType.success,
      );
    }
  }

  Future<void> _confirmDeleteBudget(BudgetProgressItem item) async {
    if (!requireLoginForFeature(
      context,
      ref,
      featureName: context.tr('Anggaran', 'Budgets'),
    )) {
      return;
    }
    final catName = context.categoryLabel(item.category.name);
    AdaptiveAlertDialog.show(
      context: context,
      title: context.tr('Hapus Anggaran $catName?', 'Delete $catName Budget?'),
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
            if (mounted) {
              ZetraxToast.show(
                context,
                message: context.tr(
                  'Anggaran $catName dihapus',
                  '$catName budget deleted',
                ),
                type: ZetraxToastType.info,
              );
            }
          },
        ),
      ],
    );
  }

  // ── 2. TARGET TABUNGAN CRUD ───────────────────────────────────────────────

  Future<void> _showGoalFormSheet({SavingGoal? editingGoal}) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Target Tabungan')) {
      return;
    }
    final saved = await showZetraxModalSheet<bool>(
      context: context,
      ref: ref,
      builder: (_) => GoalFormSheet(editingGoal: editingGoal),
    );
    if (saved == true && mounted) {
      ZetraxToast.show(
        context,
        message: editingGoal != null
            ? 'Target tabungan diperbarui'
            : 'Target tabungan berhasil ditambahkan',
        type: ZetraxToastType.success,
      );
    }
  }

  Future<void> _confirmDeleteGoal(SavingGoal goal) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Target Tabungan')) {
      return;
    }
    AdaptiveAlertDialog.show(
      context: context,
      title: 'Hapus Target "${goal.name}"?',
      message: 'Progres target tabungan ini akan dihapus dari daftar.',
      actions: [
        AlertAction(
          title: 'Batal',
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: 'Hapus',
          style: AlertActionStyle.destructive,
          onPressed: () async {
            await ref.read(financeRepositoryProvider).deleteSavingGoal(goal.id);
            HapticFeedback.mediumImpact();
            if (mounted) {
              ZetraxToast.show(
                context,
                message: 'Target "${goal.name}" dihapus',
                type: ZetraxToastType.info,
              );
            }
          },
        ),
      ],
    );
  }

  Future<void> _showDepositGoalDialog(
    SavingGoal goal,
    List<Wallet> wallets,
  ) async {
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

    final result = await showZetraxModalSheet<({int amount, String walletId})>(
      context: context,
      ref: ref,
      builder: (_) => DepositGoalSheet(goal: goal, wallets: wallets),
    );
    if (result == null || !mounted) return;

    await ref.read(financeRepositoryProvider).depositToGoal(
          goalId: goal.id,
          amount: result.amount,
          walletId: result.walletId,
        );
    HapticFeedback.mediumImpact();
    if (mounted) {
      final reached = (goal.currentAmount + result.amount) >= goal.targetAmount;
      ZetraxToast.show(
        context,
        message: reached
            ? context.tr(
                'Selamat! Target "${goal.name}" telah tercapai!',
                'Congrats! Goal "${goal.name}" has been reached!',
              )
            : context.tr(
                'Setoran ${CurrencyFormatter.formatRupiah(result.amount)} berhasil dicatat',
                'Deposit of ${CurrencyFormatter.formatRupiah(result.amount)} recorded',
              ),
        type: ZetraxToastType.success,
      );
    }
  }

  // ── 3. CICILAN CRUD + ARCHIVE + WALLET PICKER ─────────────────────────────

  Future<void> _showInstallmentFormSheet(
    List<Wallet> wallets, {
    Installment? editingInstallment,
  }) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Cicilan')) return;
    final saved = await showZetraxModalSheet<bool>(
      context: context,
      ref: ref,
      builder: (_) => InstallmentFormSheet(
        wallets: wallets,
        editingInstallment: editingInstallment,
      ),
    );
    if (saved == true && mounted) {
      ZetraxToast.show(
        context,
        message: editingInstallment != null
            ? 'Cicilan berhasil diperbarui'
            : 'Cicilan baru berhasil ditambahkan',
        type: ZetraxToastType.success,
      );
    }
  }

  Future<void> _archiveInstallment(
    Installment inst, {
    required bool archived,
  }) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Cicilan')) return;
    await ref
        .read(financeRepositoryProvider)
        .archiveInstallment(inst.id, archived: archived);
    HapticFeedback.selectionClick();
    if (mounted) {
      ZetraxToast.show(
        context,
        message: archived
            ? 'Cicilan "${inst.name}" diarsipkan'
            : 'Cicilan "${inst.name}" dipulihkan',
        type: ZetraxToastType.info,
      );
    }
  }

  Future<void> _confirmDeleteInstallment(Installment inst) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Cicilan')) return;
    AdaptiveAlertDialog.show(
      context: context,
      title: 'Hapus Cicilan "${inst.name}"?',
      message: 'Jadwal cicilan beserta riwayat pembayarannya akan dihapus.',
      actions: [
        AlertAction(
          title: 'Batal',
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: 'Hapus',
          style: AlertActionStyle.destructive,
          onPressed: () async {
            await ref
                .read(financeRepositoryProvider)
                .deleteInstallment(inst.id);
            HapticFeedback.mediumImpact();
            if (mounted) {
              ZetraxToast.show(
                context,
                message: 'Cicilan "${inst.name}" dihapus',
                type: ZetraxToastType.info,
              );
            }
          },
        ),
      ],
    );
  }

  Future<void> _payInstallment(
    Installment inst,
    List<Wallet> wallets,
  ) async {
    if (!requireLoginForFeature(context, ref, featureName: 'Cicilan')) return;
    if (wallets.isEmpty) {
      ZetraxToast.show(
        context,
        message: 'Buat dompet terlebih dahulu di tab Dompet.',
        type: ZetraxToastType.warning,
      );
      return;
    }

    // Let user choose/confirm which wallet to deduct from!
    final selectedWallet = await showZetraxModalSheet<Wallet>(
      context: context,
      ref: ref,
      builder: (_) => PayInstallmentWalletSheet(
        installment: inst,
        wallets: wallets,
      ),
    );
    if (selectedWallet == null || !mounted) return;

    if (inst.monthlyAmount > selectedWallet.currentBalance) {
      HapticFeedback.heavyImpact();
      ZetraxToast.show(
        context,
        message:
            'Saldo tidak cukup. Saldo ${selectedWallet.name} saat ini ${CurrencyFormatter.formatRupiah(selectedWallet.currentBalance)}.',
        type: ZetraxToastType.error,
      );
      return;
    }

    await ref.read(financeRepositoryProvider).payInstallment(
          installmentId: inst.id,
          walletId: selectedWallet.id,
        );
    HapticFeedback.mediumImpact();
    if (mounted) {
      ZetraxToast.show(
        context,
        message:
            'Cicilan ${inst.name} dibayar dari ${selectedWallet.name}',
        type: ZetraxToastType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isHidden = ref.watch(isBalanceHiddenProvider);
    final budgets =
        ref.watch(budgetProgressProvider).asData?.value ??
            const <BudgetProgressItem>[];
    final goals =
        ref.watch(savingGoalsProvider).asData?.value ?? const <SavingGoal>[];
    final allInstallments =
        ref.watch(installmentsProvider).asData?.value ?? const <Installment>[];
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final expenseCategories =
        ref.watch(categoriesByTypeProvider('expense')).asData?.value ??
            const <Category>[];

    return ColoredBox(
      color: c.background,
      child: CustomScrollView(
        controller: _scrollController,
        physics: PlatformInfo.isIOS
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const AlwaysScrollableScrollPhysics(),
        slivers: [
          CollapsingLargeHeader(
            largeTitle: context.tr('Anggaran', 'Budgets'),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              4,
              AppSpacing.screenPadding,
              AppSpacing.bottomScrollClearance,
            ),
            sliver: SliverList.list(
              children: [
                AdaptiveSegmentedControl(
                  labels: [
                    context.tr('Anggaran', 'Budgets'),
                    context.tr('Target', 'Goals'),
                    context.tr('Cicilan', 'Installments'),
                  ],
                  selectedIndex: _subTabIndex,
                  onValueChanged: (idx) {
                    HapticFeedback.selectionClick();
                    setState(() => _subTabIndex = idx);
                  },
                ),
                const SizedBox(height: 18),
                if (_subTabIndex == 0)
                  _buildBudgetsSection(
                    budgets,
                    expenseCategories,
                    isHidden,
                    () => _showUpsertBudgetSheet(expenseCategories),
                  )
                else if (_subTabIndex == 1)
                  _buildGoalsSection(
                    goals,
                    wallets,
                    isHidden,
                    () => _showGoalFormSheet(),
                  )
                else
                  _buildInstallmentsSection(
                    allInstallments,
                    wallets,
                    isHidden,
                    () => _showInstallmentFormSheet(wallets),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBudgetsSection(
    List<BudgetProgressItem> items,
    List<Category> expenseCategories,
    bool isHidden,
    VoidCallback onAdd,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionActionHeader(
          title: context.tr('Batas pengeluaran bulanan', 'Monthly spending limits'),
          actionLabel: context.tr('+ Atur batas', '+ Set limit'),
          onTap: onAdd,
        ),
        const SizedBox(height: 12),
        if (items.isEmpty)
          _EmptyCard(
            title: context.tr('Belum ada anggaran kategori', 'No category budgets yet'),
            subtitle: context.tr(
              'Tetapkan batas bulanan agar pengeluaran tetap terkendali.',
              'Set monthly limits to keep your spending under control.',
            ),
            buttonLabel: context.tr('Buat anggaran', 'Create budget'),
            onPressed: onAdd,
          )
        else
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            SwipeActionCard(
              borderRadius: AppSpacing.brCard,
              backdropColor: c.surfaceSecondary,
              actionWidth: 72,
              onTap: () =>
                  context.push('/budgets/budget/${items[i].budget.id}'),
              actions: [
                SwipeActionItem(
                  label: 'Edit',
                  icon: AdaptiveIcons.resolve('pencil'),
                  backgroundColor: c.brand,
                  onTap: () => _showUpsertBudgetSheet(
                    expenseCategories,
                    editingItem: items[i],
                  ),
                ),
                SwipeActionItem(
                  label: context.tr('Hapus', 'Delete'),
                  icon: AdaptiveIcons.resolve('trash'),
                  backgroundColor: c.expense,
                  onTap: () => _confirmDeleteBudget(items[i]),
                ),
              ],
              contextMenuActions: [
                AdaptiveContextMenuAction(
                  title: context.tr('Edit batas anggaran', 'Edit budget limit'),
                  icon: AdaptiveIcons.resolve('pencil'),
                  onPressed: () => _showUpsertBudgetSheet(
                    expenseCategories,
                    editingItem: items[i],
                  ),
                ),
                AdaptiveContextMenuAction(
                  title: context.tr('Hapus anggaran', 'Delete budget'),
                  icon: AdaptiveIcons.resolve('trash'),
                  isDestructive: true,
                  onPressed: () => _confirmDeleteBudget(items[i]),
                ),
              ],
              child: _BudgetCard(item: items[i], isHidden: isHidden),
            ),
          ],
        const SizedBox(height: 8),
        if (items.isNotEmpty)
          Text(
            context.tr(
              'Ketuk kartu untuk melihat detail anggaran, atau geser ke kiri untuk edit/hapus.',
              'Tap a card to view budget details, or swipe left to edit/delete.',
            ),
            style: AppTypography.caption.copyWith(color: c.muted),
          ),
      ],
    );
  }

  Widget _buildGoalsSection(
    List<SavingGoal> goals,
    List<Wallet> wallets,
    bool isHidden,
    VoidCallback onAdd,
  ) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionActionHeader(
          title: context.tr('Target tabungan aktif', 'Active saving goals'),
          actionLabel: context.tr('+ Target baru', '+ New goal'),
          onTap: onAdd,
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          _EmptyCard(
            title: context.tr('Belum ada target tabungan', 'No saving goals yet'),
            subtitle: context.tr(
              'Mulai menabung untuk dana darurat, gadget, atau liburan.',
              'Start saving for an emergency fund, gadgets, or a vacation.',
            ),
            buttonLabel: context.tr('Buat target', 'Create goal'),
            onPressed: onAdd,
          )
        else
          for (var i = 0; i < goals.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Builder(
              builder: (context) {
                final goal = goals[i];
                final ratio = goal.targetAmount <= 0
                    ? 0.0
                    : (goal.currentAmount / goal.targetAmount).clamp(0.0, 1.0);
                final pct = (ratio * 100).round();

                return SwipeActionCard(
                  borderRadius: AppSpacing.brCard,
                  backdropColor: c.surfaceSecondary,
                  actionWidth: 72,
                  onTap: () => context.push('/budgets/goal/${goal.id}'),
                  actions: [
                    SwipeActionItem(
                      label: 'Edit',
                      icon: AdaptiveIcons.resolve('pencil'),
                      backgroundColor: c.brand,
                      onTap: () => _showGoalFormSheet(editingGoal: goal),
                    ),
                    SwipeActionItem(
                      label: 'Hapus',
                      icon: AdaptiveIcons.resolve('trash'),
                      backgroundColor: c.expense,
                      onTap: () => _confirmDeleteGoal(goal),
                    ),
                  ],
                  contextMenuActions: [
                    AdaptiveContextMenuAction(
                      title: 'Edit target',
                      icon: AdaptiveIcons.resolve('pencil'),
                      onPressed: () => _showGoalFormSheet(editingGoal: goal),
                    ),
                    AdaptiveContextMenuAction(
                      title: 'Hapus target',
                      icon: AdaptiveIcons.resolve('trash'),
                      isDestructive: true,
                      onPressed: () => _confirmDeleteGoal(goal),
                    ),
                  ],
                  child: Container(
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
                            Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: c.brandSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                AdaptiveIcons.resolve(goal.iconSymbol),
                                color: c.brand,
                                size: 20,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    goal.name,
                                    style: AppTypography.bodyEmphasized.copyWith(
                                      color: c.ink,
                                    ),
                                  ),
                                  if (goal.deadline != null)
                                    Text(
                                      'Target ${DateFormatter.formatShortDate(goal.deadline!)}',
                                      style: AppTypography.caption.copyWith(
                                        color: c.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            Text(
                              '$pct%',
                              style: AppTypography.bodyEmphasized.tabular
                                  .copyWith(color: c.brand),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            minHeight: 7,
                            value: ratio,
                            backgroundColor: c.surfaceSecondary,
                            valueColor: AlwaysStoppedAnimation<Color>(c.brand),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${CurrencyFormatter.formatRupiah(goal.currentAmount, hidden: isHidden)} / ${CurrencyFormatter.formatRupiah(goal.targetAmount, hidden: isHidden)}',
                                style: AppTypography.footnote.tabular.copyWith(
                                  color: c.muted,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _CompactPillButton(
                              label: context.tr('Setor dana', 'Deposit'),
                              icon: CupertinoIcons.plus_circle_fill,
                              backgroundColor: c.brand,
                              foregroundColor: Colors.white,
                              onTap: () => _showDepositGoalDialog(goal, wallets),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
      ],
    );
  }

  Widget _buildInstallmentsSection(
    List<Installment> allInstallments,
    List<Wallet> wallets,
    bool isHidden,
    VoidCallback onAdd,
  ) {
    final c = context.colors;
    final activeInstallments =
        allInstallments.where((i) => i.status != 'archived').toList();
    final archivedInstallments =
        allInstallments.where((i) => i.status == 'archived').toList();
    final walletById = <String, Wallet>{for (final w in wallets) w.id: w};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionActionHeader(
          title: context.tr('Jadwal cicilan & tagihan', 'Installments & bills'),
          actionLabel: context.tr('+ Cicilan baru', '+ New installment'),
          onTap: onAdd,
        ),
        const SizedBox(height: 12),
        if (activeInstallments.isEmpty)
          _EmptyCard(
            title: context.tr('Tidak ada cicilan aktif', 'No active installments'),
            subtitle: context.tr(
              'Catat cicilan agar jatuh tempo selalu terpantau rapi.',
              'Track your installments so due dates never slip by.',
            ),
            buttonLabel: context.tr('Tambah cicilan', 'Add installment'),
            onPressed: onAdd,
          )
        else
          for (var i = 0; i < activeInstallments.length; i++) ...[
            if (i > 0) const SizedBox(height: 14),
            Builder(
              builder: (context) {
                final inst = activeInstallments[i];
                final isPaidOff = inst.paidTenor >= inst.totalTenor;
                final remainingTenor =
                    (inst.totalTenor - inst.paidTenor).clamp(0, inst.totalTenor);
                final remainingTotal = remainingTenor * inst.monthlyAmount;
                final progress = inst.totalTenor <= 0
                    ? 0.0
                    : (inst.paidTenor / inst.totalTenor).clamp(0.0, 1.0);
                final progressPct = (progress * 100).round();
                final linkedWallet = inst.walletId != null
                    ? walletById[inst.walletId!]
                    : null;

                return SwipeActionCard(
                  borderRadius: AppSpacing.brCard,
                  backdropColor: c.surfaceSecondary,
                  actionWidth: 68,
                  onTap: () => context.push('/budgets/installment/${inst.id}'),
                  actions: [
                    SwipeActionItem(
                      label: context.tr('Arsipkan', 'Archive'),
                      icon: Icons.archive_outlined,
                      backgroundColor: c.warning,
                      onTap: () => _archiveInstallment(inst, archived: true),
                    ),
                    SwipeActionItem(
                      label: 'Edit',
                      icon: AdaptiveIcons.resolve('pencil'),
                      backgroundColor: c.brand,
                      onTap: () => _showInstallmentFormSheet(
                        wallets,
                        editingInstallment: inst,
                      ),
                    ),
                    SwipeActionItem(
                      label: context.tr('Hapus', 'Delete'),
                      icon: AdaptiveIcons.resolve('trash'),
                      backgroundColor: c.expense,
                      onTap: () => _confirmDeleteInstallment(inst),
                    ),
                  ],
                  contextMenuActions: [
                    AdaptiveContextMenuAction(
                      title: context.tr('Edit cicilan', 'Edit installment'),
                      icon: AdaptiveIcons.resolve('pencil'),
                      onPressed: () => _showInstallmentFormSheet(
                        wallets,
                        editingInstallment: inst,
                      ),
                    ),
                    AdaptiveContextMenuAction(
                      title: context.tr('Arsipkan cicilan', 'Archive installment'),
                      icon: Icons.archive_outlined,
                      onPressed: () =>
                          _archiveInstallment(inst, archived: true),
                    ),
                    AdaptiveContextMenuAction(
                      title: context.tr('Hapus cicilan', 'Delete installment'),
                      icon: AdaptiveIcons.resolve('trash'),
                      isDestructive: true,
                      onPressed: () => _confirmDeleteInstallment(inst),
                    ),
                  ],
                  child: Container(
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
                                inst.name,
                                style: AppTypography.bodyEmphasized.copyWith(
                                  color: c.ink,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: isPaidOff
                                    ? c.brandSoft
                                    : c.warning.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                isPaidOff
                                    ? context.tr('Lunas', 'Paid off')
                                    : '${inst.paidTenor} ${context.tr('dari', 'of')} ${inst.totalTenor}',
                                style: AppTypography.caption.copyWith(
                                  color: isPaidOff ? c.brand : c.warning,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${CurrencyFormatter.formatRupiah(inst.monthlyAmount, hidden: isHidden)} / ${context.tr('bulan', 'month')}',
                          style: AppTypography.title3.tabular.copyWith(
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Progress Bar Line on Installment Card
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  minHeight: 7,
                                  value: progress,
                                  backgroundColor: c.surfaceSecondary,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isPaidOff ? c.income : c.brand,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '$progressPct%',
                              style: AppTypography.caption.tabular.copyWith(
                                color: isPaidOff ? c.income : c.brand,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          isPaidOff
                              ? context.tr(
                                  'Seluruh tenor telah lunas',
                                  'All installments paid off',
                                )
                              : context.tr(
                                  'Jatuh tempo tgl ${inst.dueDay} \u2022 Sisa ${CurrencyFormatter.formatRupiah(remainingTotal, hidden: isHidden)}',
                                  'Due on day ${inst.dueDay} \u2022 Remaining ${CurrencyFormatter.formatRupiah(remainingTotal, hidden: isHidden)}',
                                ),
                          style: AppTypography.footnote.copyWith(color: c.muted),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Icon(
                                    AdaptiveIcons.resolve('wallet.pass'),
                                    size: 14,
                                    color: c.muted,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      linkedWallet != null
                                          ? '${context.tr('Dompet', 'Wallet')}: ${linkedWallet.name}'
                                          : context.tr(
                                              'Pilih dompet saat bayar',
                                              'Select wallet on payment',
                                            ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.caption.copyWith(
                                        color: c.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isPaidOff) ...[
                              const SizedBox(width: 10),
                              _CompactPillButton(
                                label: context.tr('Bayar Cicilan', 'Pay Now'),
                                icon: CupertinoIcons.checkmark_circle_fill,
                                backgroundColor: c.brand,
                                foregroundColor: Colors.white,
                                onTap: () => _payInstallment(inst, wallets),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        if (archivedInstallments.isNotEmpty) ...[
          const SizedBox(height: 20),
          Material(
            color: c.surface,
            borderRadius: AppSpacing.brCard,
            clipBehavior: Clip.antiAlias,
            child: AdaptiveExpansionTile(
              title: Text(
                '${context.tr('Cicilan diarsipkan', 'Archived installments')} (${archivedInstallments.length})',
                style: AppTypography.subheadlineEmphasized.copyWith(
                  color: c.muted,
                ),
              ),
              children: [
                for (final inst in archivedInstallments)
                  ListTile(
                    title: Text(
                      inst.name,
                      style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                    ),
                    subtitle: Text(
                      '${inst.paidTenor}/${inst.totalTenor} tenor \u2022 ${CurrencyFormatter.formatRupiah(inst.monthlyAmount, hidden: isHidden)}/bln',
                      style: AppTypography.caption.copyWith(color: c.muted),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _CompactPillButton(
                          label: context.tr('Pulihkan', 'Restore'),
                          backgroundColor: c.brandSoft,
                          foregroundColor: c.brand,
                          onTap: () =>
                              _archiveInstallment(inst, archived: false),
                        ),
                        const SizedBox(width: 6),
                        IconButton(
                          onPressed: () => _confirmDeleteInstallment(inst),
                          icon: Icon(
                            CupertinoIcons.trash,
                            size: 18,
                            color: c.expense,
                          ),
                        ),
                      ],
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

class _CompactPillButton extends StatelessWidget {
  const _CompactPillButton({
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onTap,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InteractiveTapScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 15, color: foregroundColor),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: AppTypography.footnoteEmphasized.copyWith(
                color: foregroundColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.item, required this.isHidden});

  final BudgetProgressItem item;
  final bool isHidden;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final barColor = item.isOverBudget
        ? c.expense
        : (item.isNearLimit ? c.warning : c.brand);
    final pct = (item.ratio * 100).round();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                AdaptiveIcons.resolve(item.category.iconSymbol),
                size: 20,
                color: barColor,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.categoryLabel(item.category.name),
                  style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                ),
              ),
              Text(
                '$pct%',
                style: AppTypography.footnoteEmphasized.tabular.copyWith(
                  color: barColor,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                CupertinoIcons.chevron_right,
                size: 14,
                color: c.muted,
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: item.ratio.clamp(0.0, 1.0),
              backgroundColor: c.surfaceSecondary,
              valueColor: AlwaysStoppedAnimation<Color>(barColor),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            '${CurrencyFormatter.formatRupiah(item.spentAmount, hidden: isHidden)} ${context.tr('terpakai dari', 'spent of')} ${CurrencyFormatter.formatRupiah(item.budget.limitAmount, hidden: isHidden)}',
            style: AppTypography.footnote.tabular.copyWith(color: c.muted),
          ),
        ],
      ),
    );
  }
}

class _SectionActionHeader extends StatelessWidget {
  const _SectionActionHeader({
    required this.title,
    required this.actionLabel,
    required this.onTap,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: Text(
              actionLabel,
              style: AppTypography.footnoteEmphasized.copyWith(color: c.brand),
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brCard,
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: AppTypography.footnote.copyWith(color: c.muted),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: 210,
            height: 44,
            child: _PrimarySheetButton(
              label: buttonLabel,
              onPressed: onPressed,
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimarySheetButton extends StatelessWidget {
  const _PrimarySheetButton({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InteractiveTapScale(
      onTap: onPressed,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: onPressed == null
              ? c.muted.withValues(alpha: 0.4)
              : c.brand,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          label,
          style: AppTypography.bodyEmphasized.copyWith(color: Colors.white),
        ),
      ),
    );
  }
}

class _SheetInputField extends StatelessWidget {
  const _SheetInputField({
    required this.controller,
    required this.placeholder,
    this.keyboardType,
    this.inputFormatters,
  });

  final TextEditingController controller;
  final String placeholder;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: c.surfaceSecondary,
        borderRadius: AppSpacing.brCompact,
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        style: AppTypography.body.copyWith(color: c.ink),
        decoration: InputDecoration(
          hintText: placeholder,
          hintStyle: AppTypography.subheadline.copyWith(color: c.muted),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
        ),
      ),
    );
  }
}

class UpsertBudgetSheet extends ConsumerStatefulWidget {
  const UpsertBudgetSheet({
    super.key,
    required this.categories,
    this.editingItem,
  });

  final List<Category> categories;
  final BudgetProgressItem? editingItem;

  @override
  ConsumerState<UpsertBudgetSheet> createState() => _UpsertBudgetSheetState();
}

class _UpsertBudgetSheetState extends ConsumerState<UpsertBudgetSheet> {
  late String _categoryId;
  late final TextEditingController _amountCtrl;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _categoryId =
        widget.editingItem?.category.id ?? widget.categories.first.id;
    _amountCtrl = TextEditingController(
      text: widget.editingItem != null
          ? CurrencyThousandInputFormatter.formatBaseIdrForInput(
              widget.editingItem!.budget.limitAmount,
            )
          : '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final val = CurrencyThousandInputFormatter.parseFormattedToBaseIdr(
      _amountCtrl.text,
    );
    if (val <= 0) {
      setState(() => _error = 'Masukkan batas nominal lebih dari 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(financeRepositoryProvider).upsertBudget(
            categoryId: _categoryId,
            limitAmount: val,
          );
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menyimpan anggaran: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              widget.editingItem != null
                  ? context.tr('Edit Anggaran Bulanan', 'Edit Monthly Budget')
                  : context.tr('Atur Anggaran Bulanan', 'Set Monthly Budget'),
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in widget.categories)
                  GestureDetector(
                    onTap: widget.editingItem != null
                        ? null
                        : () => setState(() => _categoryId = cat.id),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: _categoryId == cat.id
                            ? c.brand
                            : c.surfaceSecondary,
                        borderRadius: AppSpacing.brChip,
                      ),
                      child: Text(
                        context.categoryLabel(cat.name),
                        style: AppTypography.footnote.copyWith(
                          color: _categoryId == cat.id ? Colors.white : c.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _SheetInputField(
              controller: _amountCtrl,
              placeholder:
                  '${context.tr('Batas nominal bulanan', 'Monthly limit')} (${CurrencyFormatter.activeCurrency.symbol.trim()})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [CurrencyThousandInputFormatter()],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 18),
            _PrimarySheetButton(
              label: _saving
                  ? context.tr('Menyimpan...', 'Saving...')
                  : context.tr('Simpan Anggaran', 'Save Budget'),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class GoalFormSheet extends ConsumerStatefulWidget {
  const GoalFormSheet({super.key, this.editingGoal});

  final SavingGoal? editingGoal;

  @override
  ConsumerState<GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends ConsumerState<GoalFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _targetCtrl;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.editingGoal?.name ?? '');
    _targetCtrl = TextEditingController(
      text: widget.editingGoal != null
          ? CurrencyThousandInputFormatter.formatBaseIdrForInput(
              widget.editingGoal!.targetAmount,
            )
          : '',
    );
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _targetCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    final target = CurrencyThousandInputFormatter.parseFormattedToBaseIdr(
      _targetCtrl.text,
    );
    if (name.isEmpty) {
      setState(() => _error = 'Masukkan nama target tabungan.');
      return;
    }
    if (target <= 0) {
      setState(() => _error = 'Masukkan target nominal lebih dari 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(financeRepositoryProvider);
      if (widget.editingGoal != null) {
        await repo.updateSavingGoal(
          id: widget.editingGoal!.id,
          name: name,
          targetAmount: target,
        );
      } else {
        await repo.createSavingGoal(
          name: name,
          targetAmount: target,
          deadline: DateTime.now().add(const Duration(days: 180)),
        );
      }
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menyimpan target: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              widget.editingGoal != null
                  ? context.tr('Edit Target Tabungan', 'Edit Saving Goal')
                  : context.tr('Buat Target Tabungan', 'Create Saving Goal'),
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 16),
            _SheetInputField(
              controller: _nameCtrl,
              placeholder: context.tr(
                'Nama target (mis. Dana Darurat / Laptop)',
                'Goal name (e.g. Emergency Fund / Laptop)',
              ),
            ),
            const SizedBox(height: 12),
            _SheetInputField(
              controller: _targetCtrl,
              placeholder:
                  '${context.tr('Target nominal', 'Target amount')} (${CurrencyFormatter.activeCurrency.symbol.trim()})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [CurrencyThousandInputFormatter()],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 18),
            _PrimarySheetButton(
              label: _saving
                  ? context.tr('Menyimpan...', 'Saving...')
                  : (widget.editingGoal != null
                      ? context.tr('Simpan Perubahan', 'Save Changes')
                      : context.tr('Simpan Target', 'Save Goal')),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class InstallmentFormSheet extends ConsumerStatefulWidget {
  const InstallmentFormSheet({
    super.key,
    required this.wallets,
    this.editingInstallment,
  });

  final List<Wallet> wallets;
  final Installment? editingInstallment;

  @override
  ConsumerState<InstallmentFormSheet> createState() =>
      _InstallmentFormSheetState();
}

class _InstallmentFormSheetState extends ConsumerState<InstallmentFormSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _monthlyCtrl;
  late final TextEditingController _tenorCtrl;
  late final TextEditingController _dueDayCtrl;
  String? _selectedWalletId;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final e = widget.editingInstallment;
    _nameCtrl = TextEditingController(text: e?.name ?? '');
    _monthlyCtrl = TextEditingController(
      text: e != null
          ? CurrencyThousandInputFormatter.formatBaseIdrForInput(
              e.monthlyAmount,
            )
          : '',
    );
    _tenorCtrl = TextEditingController(text: '${e?.totalTenor ?? 12}');
    _dueDayCtrl = TextEditingController(text: '${e?.dueDay ?? 5}');
    _selectedWalletId = e?.walletId ?? widget.wallets.firstOrNull?.id;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _monthlyCtrl.dispose();
    _tenorCtrl.dispose();
    _dueDayCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    final monthly = CurrencyThousandInputFormatter.parseFormattedToBaseIdr(
      _monthlyCtrl.text,
    );
    final tenor = int.tryParse(_tenorCtrl.text.trim()) ?? 0;
    final dueDay = (int.tryParse(_dueDayCtrl.text.trim()) ?? 5).clamp(1, 31);

    if (name.isEmpty) {
      setState(() => _error = 'Masukkan nama cicilan.');
      return;
    }
    if (monthly <= 0 || tenor <= 0) {
      setState(() => _error = 'Nominal bulanan & tenor harus lebih dari 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final repo = ref.read(financeRepositoryProvider);
      if (widget.editingInstallment != null) {
        await repo.updateInstallment(
          id: widget.editingInstallment!.id,
          name: name,
          totalAmount: monthly * tenor,
          totalTenor: tenor,
          monthlyAmount: monthly,
          dueDay: dueDay,
          walletId: _selectedWalletId,
        );
      } else {
        await repo.createInstallment(
          name: name,
          totalAmount: monthly * tenor,
          totalTenor: tenor,
          monthlyAmount: monthly,
          dueDay: dueDay,
          walletId: _selectedWalletId,
        );
      }
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menyimpan cicilan: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 20),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              widget.editingInstallment != null
                  ? context.tr('Edit Cicilan', 'Edit Installment')
                  : context.tr('Tambah Cicilan Baru', 'Add New Installment'),
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 14),
            _SheetInputField(
              controller: _nameCtrl,
              placeholder: context.tr(
                'Nama cicilan (mis. Motor / Kamera)',
                'Installment name (e.g. Car / Camera)',
              ),
            ),
            const SizedBox(height: 10),
            _SheetInputField(
              controller: _monthlyCtrl,
              placeholder:
                  '${context.tr('Tagihan per bulan', 'Monthly payment')} (${CurrencyFormatter.activeCurrency.symbol.trim()})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [CurrencyThousandInputFormatter()],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SheetInputField(
                    controller: _tenorCtrl,
                    placeholder: context.tr('Tenor (bln)', 'Tenor (mo)'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _SheetInputField(
                    controller: _dueDayCtrl,
                    placeholder: context.tr('Tgl jatuh tempo', 'Due day'),
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  ),
                ),
              ],
            ),
            if (widget.wallets.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                context.tr('Dompet yang dipotong:', 'Deduct from wallet:'),
                style: AppTypography.caption.copyWith(
                  color: c.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final w in widget.wallets)
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedWalletId = w.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: _selectedWalletId == w.id
                              ? c.brand
                              : c.surfaceSecondary,
                          borderRadius: AppSpacing.brChip,
                        ),
                        child: Text(
                          '${w.name} (${CurrencyFormatter.formatRupiah(w.currentBalance)})',
                          style: AppTypography.caption.copyWith(
                            color: _selectedWalletId == w.id
                                ? Colors.white
                                : c.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 18),
            _PrimarySheetButton(
              label: _saving
                  ? context.tr('Menyimpan...', 'Saving...')
                  : (widget.editingInstallment != null
                      ? context.tr('Simpan Perubahan', 'Save Changes')
                      : context.tr('Simpan Cicilan', 'Save Installment')),
              onPressed: _saving ? null : _submit,
            ),
          ],
        ),
      ),
    );
  }
}

class PayInstallmentWalletSheet extends StatefulWidget {
  const PayInstallmentWalletSheet({
    super.key,
    required this.installment,
    required this.wallets,
  });

  final Installment installment;
  final List<Wallet> wallets;

  @override
  State<PayInstallmentWalletSheet> createState() =>
      _PayInstallmentWalletSheetState();
}

class _PayInstallmentWalletSheetState
    extends State<PayInstallmentWalletSheet> {
  late String _selectedId;

  @override
  void initState() {
    super.initState();
    final matched = widget.wallets
        .where((w) => w.id == widget.installment.walletId)
        .firstOrNull;
    _selectedId = matched?.id ?? widget.wallets.first.id;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final selectedWallet =
        widget.wallets.where((w) => w.id == _selectedId).firstOrNull ??
            widget.wallets.first;
    final hasEnough =
        selectedWallet.currentBalance >= widget.installment.monthlyAmount;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              '${context.tr('Bayar Cicilan', 'Pay Installment')} ${widget.installment.name}',
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr(
                'Tagihan ke-${widget.installment.paidTenor + 1}: ${CurrencyFormatter.formatRupiah(widget.installment.monthlyAmount)}. Pilih dompet yang akan dipotong:',
                'Payment #${widget.installment.paidTenor + 1}: ${CurrencyFormatter.formatRupiah(widget.installment.monthlyAmount)}. Select wallet to deduct:',
              ),
              style: AppTypography.footnote.copyWith(color: c.muted),
            ),
            const SizedBox(height: 14),
            for (final w in widget.wallets)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _selectedId = w.id);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedId == w.id ? c.brandSoft : c.surfaceSecondary,
                    borderRadius: AppSpacing.brCompact,
                    border: Border.all(
                      color:
                          _selectedId == w.id ? c.brand : Colors.transparent,
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AdaptiveIcons.resolve(w.iconSymbol),
                        size: 20,
                        color: _selectedId == w.id ? c.brand : c.ink,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          w.name,
                          style: AppTypography.bodyEmphasized.copyWith(
                            color: _selectedId == w.id ? c.brand : c.ink,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatRupiah(w.currentBalance),
                        style: AppTypography.footnote.tabular.copyWith(
                          color: w.currentBalance <
                                  widget.installment.monthlyAmount
                              ? c.expense
                              : c.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (!hasEnough) ...[
              const SizedBox(height: 6),
              Text(
                context.tr(
                  'Saldo dompet ${selectedWallet.name} tidak cukup untuk membayar cicilan ini.',
                  '${selectedWallet.name} balance is insufficient to pay this installment.',
                ),
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 14),
            _PrimarySheetButton(
              label: context.tr('Konfirmasi Bayar', 'Confirm Payment'),
              onPressed: () => Navigator.of(context).pop(selectedWallet),
            ),
          ],
        ),
      ),
    );
  }
}


/// Smooth bottom sheet to deposit funds into a Saving Goal with wallet picker,
/// automatic thousand separator input, quick amount chips & insufficient balance guard.
class DepositGoalSheet extends StatefulWidget {
  const DepositGoalSheet({
    super.key,
    required this.goal,
    required this.wallets,
  });

  final SavingGoal goal;
  final List<Wallet> wallets;

  @override
  State<DepositGoalSheet> createState() => _DepositGoalSheetState();
}

class _DepositGoalSheetState extends State<DepositGoalSheet> {
  final TextEditingController _amountCtrl = TextEditingController();
  late String _selectedWalletId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final matched = widget.wallets
        .where((w) => w.id == widget.goal.sourceWalletId)
        .firstOrNull;
    _selectedWalletId = matched?.id ?? widget.wallets.first.id;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final amount = CurrencyThousandInputFormatter.parseFormattedToBaseIdr(
      _amountCtrl.text,
    );
    if (amount <= 0) {
      setState(() {
        _error = context.tr(
          'Masukkan nominal setoran lebih dari 0.',
          'Enter a deposit amount greater than 0.',
        );
      });
      return;
    }
    final wallet =
        widget.wallets.where((w) => w.id == _selectedWalletId).firstOrNull ??
            widget.wallets.first;
    if (amount > wallet.currentBalance) {
      HapticFeedback.heavyImpact();
      setState(() {
        _error = context.tr(
          'Saldo tidak cukup. Saldo ${wallet.name} saat ini ${CurrencyFormatter.formatRupiah(wallet.currentBalance)}.',
          'Insufficient balance. ${wallet.name} current balance is ${CurrencyFormatter.formatRupiah(wallet.currentBalance)}.',
        );
      });
      return;
    }
    Navigator.of(context).pop((amount: amount, walletId: wallet.id));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bottomInset =
        MediaQuery.viewInsetsOf(context).bottom +
        MediaQuery.paddingOf(context).bottom;
    final remaining = (widget.goal.targetAmount - widget.goal.currentAmount)
        .clamp(0, widget.goal.targetAmount);

    final quickPresets = <int>[
      100000,
      250000,
      500000,
      if (remaining > 0 && remaining != 100000 && remaining != 250000 && remaining != 500000)
        remaining,
    ];

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 22),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
              '${context.tr('Setor ke', 'Deposit to')} ${widget.goal.name}',
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 4),
            Text(
              remaining > 0
                  ? '${context.tr('Sisa target', 'Remaining')}: ${CurrencyFormatter.formatRupiah(remaining)}'
                  : context.tr('Target sudah tercapai!', 'Goal already reached!'),
              style: AppTypography.footnote.copyWith(color: c.muted),
            ),
            const SizedBox(height: 14),
            _SheetInputField(
              controller: _amountCtrl,
              placeholder:
                  '${context.tr('Nominal setoran', 'Deposit amount')} (${CurrencyFormatter.activeCurrency.symbol.trim()})',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [CurrencyThousandInputFormatter()],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in quickPresets)
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _error = null;
                        _amountCtrl.text = CurrencyThousandInputFormatter
                            .formatBaseIdrForInput(preset);
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: c.brandSoft,
                        borderRadius: AppSpacing.brChip,
                      ),
                      child: Text(
                        preset == remaining
                            ? context.tr('Lunasi Sisa', 'Complete Goal')
                            : '+${CurrencyFormatter.formatRupiah(preset)}',
                        style: AppTypography.caption.copyWith(
                          color: c.brand,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              context.tr('Pilih dompet sumber:', 'Select source wallet:'),
              style: AppTypography.caption.copyWith(
                color: c.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final w in widget.wallets)
              GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _selectedWalletId = w.id;
                    _error = null;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    color: _selectedWalletId == w.id
                        ? c.brandSoft
                        : c.surfaceSecondary,
                    borderRadius: AppSpacing.brCompact,
                    border: Border.all(
                      color: _selectedWalletId == w.id
                          ? c.brand
                          : Colors.transparent,
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AdaptiveIcons.resolve(w.iconSymbol),
                        size: 19,
                        color: _selectedWalletId == w.id ? c.brand : c.ink,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          w.name,
                          style: AppTypography.subheadlineEmphasized.copyWith(
                            color: _selectedWalletId == w.id ? c.brand : c.ink,
                          ),
                        ),
                      ),
                      Text(
                        CurrencyFormatter.formatRupiah(w.currentBalance),
                        style: AppTypography.footnote.tabular.copyWith(
                          color: c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 14),
            _PrimarySheetButton(
              label: context.tr('Setor Sekarang', 'Deposit Now'),
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
