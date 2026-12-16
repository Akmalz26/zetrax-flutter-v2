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
import '../../transactions/presentation/transaction_form_sheet.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Tab 4: Multi-Dompet (`PRD.md` §6.5).
/// Supports full CRUD (Create, Edit, Archive/Restore, Delete) via button,
/// left-swipe (`Arsipkan · Edit · Hapus`), and long-press context menu.
class WalletsScreen extends ConsumerStatefulWidget {
  const WalletsScreen({super.key});

  @override
  ConsumerState<WalletsScreen> createState() => _WalletsScreenState();
}

class _WalletsScreenState extends ConsumerState<WalletsScreen> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _openCreateOrEditWallet([Wallet? wallet]) async {
    if (!requireLoginForFeature(
      context,
      ref,
      featureName: 'Kelola Multi-Dompet',
    )) {
      return;
    }
    final saved = await showZetraxModalSheet<bool>(
      context: context,
      ref: ref,
      builder: (_) => _WalletFormSheet(editingWallet: wallet),
    );
    if (saved == true && mounted) {
      ZetraxToast.show(
        context,
        message: wallet != null
            ? context.tr('Dompet berhasil diperbarui', 'Wallet updated')
            : context.tr('Dompet baru berhasil ditambahkan', 'New wallet added'),
        type: ZetraxToastType.success,
      );
    }
  }

  Future<void> _archiveWallet(Wallet w, {required bool archived}) async {
    if (!requireLoginForFeature(
      context,
      ref,
      featureName: 'Kelola Multi-Dompet',
    )) {
      return;
    }
    await ref.read(financeRepositoryProvider).updateWallet(
          id: w.id,
          name: w.name,
          type: w.type,
          iconSymbol: w.iconSymbol,
          colorValue: w.colorValue,
          isArchived: archived,
        );
    HapticFeedback.selectionClick();
    if (mounted) {
      ZetraxToast.show(
        context,
        message: archived
            ? context.tr('Dompet "${w.name}" diarsipkan', 'Wallet "${w.name}" archived')
            : context.tr('Dompet "${w.name}" dipulihkan', 'Wallet "${w.name}" restored'),
        type: ZetraxToastType.info,
      );
    }
  }

  Future<void> _confirmDeleteWallet(Wallet w) async {
    if (!requireLoginForFeature(
      context,
      ref,
      featureName: 'Kelola Multi-Dompet',
    )) {
      return;
    }
    AdaptiveAlertDialog.show(
      context: context,
      title: context.tr('Hapus Dompet "${w.name}"?', 'Delete Wallet "${w.name}"?'),
      message: context.tr(
        'Dompet ini beserta transaksi yang terkait dengannya akan dihapus secara permanen. Gunakan "Arsipkan" jika ingin menyimpan riwayat transaksi.',
        'This wallet and its associated transactions will be permanently deleted. Use "Archive" to keep transaction history.',
      ),
      icon: PlatformInfo.isIOS26OrHigher() ? 'trash.fill' : Icons.delete_rounded,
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
            await ref.read(financeRepositoryProvider).deleteWallet(w.id);
            HapticFeedback.heavyImpact();
            if (mounted) {
              ZetraxToast.show(
                context,
                message: context.tr(
                  'Dompet "${w.name}" telah dihapus',
                  'Wallet "${w.name}" deleted',
                ),
                type: ZetraxToastType.info,
              );
            }
          },
        ),
      ],
    );
  }

  String _walletTypeLabel(BuildContext context, String type) {
    return switch (type) {
      'bank' => context.tr('Rekening Bank', 'Bank Account'),
      'ewallet' => 'E-Wallet',
      'cash' => context.tr('Tunai', 'Cash'),
      'creditCard' => context.tr('Kartu Kredit', 'Credit Card'),
      _ => context.tr('Lainnya', 'Other'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isHidden = ref.watch(isBalanceHiddenProvider);
    final allWallets =
        ref.watch(allWalletsProvider).asData?.value ?? const <Wallet>[];
    final activeWallets = allWallets.where((w) => !w.isArchived).toList();
    final archivedWallets = allWallets.where((w) => w.isArchived).toList();
    final totalNetWorth = activeWallets.fold<int>(
      0,
      (sum, w) => sum + w.currentBalance,
    );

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
            largeTitle: context.tr('Dompet', 'Wallets'),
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
                // Net Worth Hero Card (Pure Solid Color)
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: c.brand,
                    borderRadius: AppSpacing.brHero,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'Total saldo aktif (${activeWallets.length} dompet)',
                          'Total active balance (${activeWallets.length} wallets)',
                        ),
                        style: AppTypography.footnote.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        CurrencyFormatter.formatRupiah(
                          totalNetWorth,
                          hidden: isHidden,
                        ),
                        style: AppTypography.largeTitle.tabular.copyWith(
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: InteractiveTapScale(
                              onTap: () => _openCreateOrEditWallet(),
                              child: Container(
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  context.tr('+ Dompet baru', '+ New wallet'),
                                  style: AppTypography.footnoteEmphasized
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: InteractiveTapScale(
                              onTap: () async {
                                if (!requireLoginForFeature(
                                  context,
                                  ref,
                                  featureName: 'Transfer antar dompet',
                                )) {
                                  return;
                                }
                                await TransactionFormSheet.show(
                                  context,
                                  ref,
                                  initialType: 'transfer',
                                );
                              },
                              child: Container(
                                height: 40,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  context.tr('Transfer saldo', 'Transfer'),
                                  style: AppTypography.footnoteEmphasized
                                      .copyWith(color: Colors.white),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  context.tr('Daftar dompet', 'Your wallets'),
                  style: AppTypography.title3.copyWith(color: c.ink),
                ),
                const SizedBox(height: 12),
                if (activeWallets.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppSpacing.brCard,
                    ),
                    child: Column(
                      children: [
                        Icon(
                          AdaptiveIcons.resolve('wallet.pass'),
                          size: 40,
                          color: c.muted,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          context.tr('Belum ada dompet', 'No wallets yet'),
                          style: AppTypography.bodyEmphasized.copyWith(
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'Ketuk "+ Dompet baru" untuk menambahkan dompet bank, e-wallet, atau tunai.',
                            'Tap "+ New wallet" to add a bank account, e-wallet, or cash.',
                          ),
                          textAlign: TextAlign.center,
                          style: AppTypography.footnote.copyWith(
                            color: c.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                for (var i = 0; i < activeWallets.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _WalletCard(
                    wallet: activeWallets[i],
                    typeLabel: _walletTypeLabel(context, activeWallets[i].type),
                    isHidden: isHidden,
                    onTap: () {
                      ref.read(transactionFilterProvider.notifier).applyFilter(
                            TransactionFilter(walletId: activeWallets[i].id),
                          );
                      context.go('/transactions');
                    },
                    onEdit: () => _openCreateOrEditWallet(activeWallets[i]),
                    onMakeDefault: () {
                      if (!requireLoginForFeature(
                        context,
                        ref,
                        featureName: 'Kelola Multi-Dompet',
                      )) {
                        return;
                      }
                      final w = activeWallets[i];
                      ref.read(financeRepositoryProvider).updateWallet(
                            id: w.id,
                            name: w.name,
                            type: w.type,
                            iconSymbol: w.iconSymbol,
                            colorValue: w.colorValue,
                            isDefault: true,
                          );
                    },
                    onToggleArchive: () =>
                        _archiveWallet(activeWallets[i], archived: true),
                    onDelete: () => _confirmDeleteWallet(activeWallets[i]),
                  ),
                ],
                if (archivedWallets.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  Material(
                    color: c.surface,
                    borderRadius: AppSpacing.brCard,
                    clipBehavior: Clip.antiAlias,
                    child: AdaptiveExpansionTile(
                      title: Text(
                        '${context.tr('Dompet diarsipkan', 'Archived wallets')} (${archivedWallets.length})',
                        style: AppTypography.subheadlineEmphasized.copyWith(
                          color: c.muted,
                        ),
                      ),
                      children: [
                        for (final w in archivedWallets)
                          ListTile(
                            title: Text(
                              w.name,
                              style: AppTypography.bodyEmphasized.copyWith(
                                color: c.ink,
                              ),
                            ),
                            subtitle: Text(
                              CurrencyFormatter.formatRupiah(
                                w.currentBalance,
                                hidden: isHidden,
                              ),
                              style: AppTypography.caption.tabular.copyWith(
                                color: c.muted,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InteractiveTapScale(
                                  onTap: () =>
                                      _archiveWallet(w, archived: false),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: c.brandSoft,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      context.tr('Pulihkan', 'Restore'),
                                      style: AppTypography.caption.copyWith(
                                        color: c.brand,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  onPressed: () => _confirmDeleteWallet(w),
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
            ),
          ),
        ],
      ),
    );
  }
}

class _WalletCard extends StatelessWidget {
  const _WalletCard({
    required this.wallet,
    required this.typeLabel,
    required this.isHidden,
    required this.onTap,
    required this.onEdit,
    required this.onMakeDefault,
    required this.onToggleArchive,
    required this.onDelete,
  });

  final Wallet wallet;
  final String typeLabel;
  final bool isHidden;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onMakeDefault;
  final VoidCallback onToggleArchive;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final accent = Color(wallet.colorValue);

    return SwipeActionCard(
      borderRadius: AppSpacing.brCard,
      backdropColor: c.surfaceSecondary,
      actionWidth: 68,
      onTap: onTap,
      actions: [
        SwipeActionItem(
          label: context.tr('Arsipkan', 'Archive'),
          icon: Icons.archive_outlined,
          backgroundColor: c.warning,
          onTap: onToggleArchive,
        ),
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
          title: context.tr('Edit dompet', 'Edit wallet'),
          icon: AdaptiveIcons.resolve('pencil'),
          onPressed: onEdit,
        ),
        if (!wallet.isDefault)
          AdaptiveContextMenuAction(
            title: context.tr('Jadikan dompet utama', 'Set as primary wallet'),
            icon: Icons.star_outline_rounded,
            onPressed: onMakeDefault,
          ),
        AdaptiveContextMenuAction(
          title: context.tr('Arsipkan dompet', 'Archive wallet'),
          icon: Icons.archive_outlined,
          onPressed: onToggleArchive,
        ),
        AdaptiveContextMenuAction(
          title: context.tr('Hapus dompet', 'Delete wallet'),
          icon: AdaptiveIcons.resolve('trash'),
          isDestructive: true,
          onPressed: onDelete,
        ),
      ],
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: AppSpacing.brCard,
        ),
        child: Row(
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                AdaptiveIcons.resolve(wallet.iconSymbol),
                color: accent,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        wallet.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.bodyEmphasized.copyWith(
                          color: c.ink,
                        ),
                      ),
                      if (wallet.isDefault)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: c.brandSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            context.tr('Utama', 'Primary'),
                            style: AppTypography.caption.copyWith(
                              color: c.brand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    typeLabel,
                    style: AppTypography.footnote.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  CurrencyFormatter.formatRupiah(
                    wallet.currentBalance,
                    hidden: isHidden,
                  ),
                  style: AppTypography.bodyEmphasized.tabular.copyWith(
                    color: c.ink,
                  ),
                ),
                const SizedBox(height: 2),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onEdit,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      context.tr('Atur', 'Manage'),
                      style: AppTypography.caption.copyWith(color: c.brand),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _WalletFormSheet extends ConsumerStatefulWidget {
  const _WalletFormSheet({this.editingWallet});

  final Wallet? editingWallet;

  @override
  ConsumerState<_WalletFormSheet> createState() => _WalletFormSheetState();
}

class _WalletFormSheetState extends ConsumerState<_WalletFormSheet> {
  static const List<(String, String, String)> _types = [
    ('bank', 'Bank', 'building.columns'),
    ('ewallet', 'E-Wallet', 'iphone'),
    ('cash', 'Tunai', 'banknote.fill'),
    ('creditCard', 'Kartu', 'creditcard'),
  ];

  static const List<int> _colors = [
    0xFF136F46,
    0xFF0EA5E9,
    0xFFC77931,
    0xFF7C3AED,
    0xFFEF4444,
  ];

  late final TextEditingController _nameCtrl;
  late final TextEditingController _balanceCtrl;
  late int _typeIdx;
  late int _selectedColor;
  String? _error;
  bool _saving = false;

  bool get _isEditing => widget.editingWallet != null;

  @override
  void initState() {
    super.initState();
    final w = widget.editingWallet;
    _nameCtrl = TextEditingController(text: w?.name ?? '');
    _balanceCtrl = TextEditingController(
      text: w != null
          ? CurrencyThousandInputFormatter.formatBaseIdrForInput(
              w.initialBalance,
            )
          : '',
    );
    _typeIdx = w == null
        ? 0
        : _types.indexWhere((t) => t.$1 == w.type).clamp(0, _types.length - 1);
    _selectedColor = w?.colorValue ?? _colors.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _balanceCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Masukkan nama dompet terlebih dahulu.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final selectedType = _types[_typeIdx];
      final repo = ref.read(financeRepositoryProvider);
      if (_isEditing) {
        await repo.updateWallet(
          id: widget.editingWallet!.id,
          name: name,
          type: selectedType.$1,
          iconSymbol: selectedType.$3,
          colorValue: _selectedColor,
        );
      } else {
        final initial = CurrencyThousandInputFormatter.parseFormattedToBaseIdr(
          _balanceCtrl.text,
        );
        await repo.createWallet(
          name: name,
          type: selectedType.$1,
          iconSymbol: selectedType.$3,
          colorValue: _selectedColor,
          initialBalance: initial,
        );
      }
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = 'Gagal menyimpan dompet: $e');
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
              _isEditing
                  ? context.tr('Edit Dompet', 'Edit Wallet')
                  : context.tr('Buat Dompet Baru', 'Create New Wallet'),
              style: AppTypography.title2.copyWith(color: c.ink),
            ),
            const SizedBox(height: 14),
            AdaptiveSegmentedControl(
              labels: [
                'Bank',
                'E-Wallet',
                context.tr('Tunai', 'Cash'),
                context.tr('Kartu', 'Card'),
              ],
              selectedIndex: _typeIdx,
              onValueChanged: (i) {
                HapticFeedback.selectionClick();
                setState(() => _typeIdx = i);
              },
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: c.surfaceSecondary,
                borderRadius: AppSpacing.brCompact,
              ),
              child: TextField(
                controller: _nameCtrl,
                style: AppTypography.body.copyWith(color: c.ink),
                decoration: InputDecoration(
                  hintText: context.tr(
                    'Nama dompet (mis. Mandiri, OVO, Kas)',
                    'Wallet name (e.g. Chase, PayPal, Cash)',
                  ),
                  hintStyle: AppTypography.subheadline.copyWith(color: c.muted),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
            ),
            if (!_isEditing) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: c.surfaceSecondary,
                  borderRadius: AppSpacing.brCompact,
                ),
                child: TextField(
                  controller: _balanceCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [CurrencyThousandInputFormatter()],
                  style: AppTypography.body.copyWith(color: c.ink),
                  decoration: InputDecoration(
                    hintText:
                        '${context.tr('Saldo awal', 'Initial balance')} (${CurrencyFormatter.activeCurrency.symbol.trim()})',
                    hintStyle:
                        AppTypography.subheadline.copyWith(color: c.muted),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  context.tr('Warna kartu:', 'Card color:'),
                  style: AppTypography.footnote.copyWith(color: c.muted),
                ),
                const SizedBox(width: 12),
                for (final hex in _colors) ...[
                  GestureDetector(
                    onTap: () => setState(() => _selectedColor = hex),
                    child: Container(
                      margin: const EdgeInsets.only(right: 10),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(hex),
                        shape: BoxShape.circle,
                        border: _selectedColor == hex
                            ? Border.all(color: c.ink, width: 2.5)
                            : null,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: AppTypography.caption.copyWith(color: c.expense),
              ),
            ],
            const SizedBox(height: 20),
            InteractiveTapScale(
              onTap: _saving ? null : _submit,
              child: Container(
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _saving ? c.muted.withValues(alpha: 0.4) : c.brand,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Text(
                  _saving
                      ? context.tr('Menyimpan...', 'Saving...')
                      : (_isEditing
                          ? context.tr('Simpan Perubahan', 'Save Changes')
                          : context.tr('Tambah Dompet', 'Add Wallet')),
                  style: AppTypography.bodyEmphasized.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
