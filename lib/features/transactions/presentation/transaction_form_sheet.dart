import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/modal_sheet_helper.dart';
import '../../../../shared/widgets/smart_capture_preview_sheet.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Full-featured Add / Edit Transaction sheet matching Figma frames:
/// - `11 · Tambah pemasukan`
/// - `12 · Tambah pengeluaran`
/// - `13 · Transfer`
/// - `14 · Edit transaksi`
class TransactionFormSheet extends ConsumerStatefulWidget {
  const TransactionFormSheet({
    super.key,
    this.editingTransaction,
    this.initialType = 'expense',
    this.prefill,
  });

  final EnrichedTransaction? editingTransaction;
  final String initialType;
  final SmartCaptureResult? prefill;

  static Future<bool?> show(
    BuildContext context,
    WidgetRef ref, {
    EnrichedTransaction? editingTransaction,
    String initialType = 'expense',
    SmartCaptureResult? prefill,
  }) {
    return showZetraxModalSheet<bool>(
      context: context,
      ref: ref,
      builder: (_) => TransactionFormSheet(
        editingTransaction: editingTransaction,
        initialType: initialType,
        prefill: prefill,
      ),
    );
  }

  @override
  ConsumerState<TransactionFormSheet> createState() =>
      _TransactionFormSheetState();
}

class _TransactionFormSheetState extends ConsumerState<TransactionFormSheet> {
  static const List<String> _types = <String>['income', 'expense', 'transfer'];

  late int _typeIndex;
  late final TextEditingController _amountCtrl;
  String? _selectedCategoryId;
  String? _selectedWalletId;
  String? _destinationWalletId;
  late DateTime _selectedDate;
  String _titleText = '';
  String _noteText = '';
  String _source = 'manual';
  bool _saving = false;
  String? _balanceError;

  bool get _isEditing => widget.editingTransaction != null;
  String get _currentType => _types[_typeIndex];

  bool get _allowDecimals {
    final code = CurrencyFormatter.activeCurrencyCode;
    return code != 'IDR' && code != 'JPY';
  }

  /// Parses the exact value typed by the user in the currently active display currency.
  double get _enteredDisplayAmount =>
      CurrencyThousandInputFormatter.parseFormattedAmount(_amountCtrl.text);

  /// Converts the entered display-currency amount back to base-IDR integer units for storage.
  int get _baseIdrAmount =>
      CurrencyThousandInputFormatter.parseFormattedToBaseIdr(_amountCtrl.text);

  String _formatInitialDisplayValue(int baseIdrAmount) =>
      CurrencyThousandInputFormatter.formatBaseIdrForInput(baseIdrAmount);

  @override
  void initState() {
    super.initState();
    final edit = widget.editingTransaction;
    final prefill = widget.prefill;
    if (edit != null) {
      final tx = edit.transaction;
      _typeIndex = _types.indexOf(tx.type).clamp(0, 2);
      _amountCtrl = TextEditingController(
        text: _formatInitialDisplayValue(tx.amount),
      );
      _selectedCategoryId = tx.categoryId;
      _selectedWalletId = tx.walletId;
      _destinationWalletId = tx.destinationWalletId;
      _selectedDate = tx.occurredAt;
      _titleText = tx.title;
      _noteText = tx.note;
      _source = tx.source;
    } else if (prefill != null) {
      _typeIndex = _types.indexOf(prefill.type).clamp(0, 2);
      _amountCtrl = TextEditingController(
        text: _formatInitialDisplayValue(prefill.amount),
      );
      _selectedCategoryId = prefill.categoryId;
      _selectedDate = DateTime.now();
      _titleText = prefill.title;
      _noteText = prefill.note;
      _source = prefill.source;
    } else {
      _typeIndex = _types.indexOf(widget.initialType).clamp(0, 2);
      _amountCtrl = TextEditingController();
      _selectedDate = DateTime.now();
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  Future<void> _editNoteAndTitle() async {
    final initial = _titleText.isNotEmpty ? _titleText : _noteText;
    final entered = await AdaptiveAlertDialog.inputShow(
      context: context,
      title: context.tr('Catatan transaksi', 'Transaction note'),
      message: context.tr(
        'Masukkan judul singkat atau keterangan transaksi',
        'Enter a short title or description for this transaction',
      ),
      icon: PlatformInfo.isIOS26OrHigher() ? 'pencil' : Icons.edit_note_rounded,
      input: AdaptiveAlertDialogInput(
        placeholder: _currentType == 'transfer'
            ? context.tr('Mis. Pindah saldo', 'e.g. Balance transfer')
            : context.tr('Mis. Makan siang di kantor', 'e.g. Lunch at office'),
        initialValue: initial,
      ),
      actions: [
        AlertAction(
          title: context.tr('Batal', 'Cancel'),
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: context.tr('Simpan', 'Save'),
          style: AlertActionStyle.primary,
          onPressed: () {},
        ),
      ],
    );
    if (entered != null && mounted) {
      setState(() {
        _titleText = entered.trim();
        _noteText = entered.trim();
      });
    }
  }

  Future<void> _pickDate() async {
    final picked = await AdaptiveDatePicker.show(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      final now = DateTime.now();
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          now.hour,
          now.minute,
        );
      });
    }
  }

  Future<void> _pickWallet(
    List<Wallet> wallets, {
    required bool isDestination,
  }) async {
    if (wallets.isEmpty) return;
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(
          isDestination
              ? ctx.tr('Pilih Dompet Tujuan', 'Select Destination Wallet')
              : ctx.tr('Pilih Dompet', 'Select Wallet'),
        ),
        actions: [
          for (final w in wallets)
            CupertinoActionSheetAction(
              onPressed: () {
                setState(() {
                  _balanceError = null;
                  if (isDestination) {
                    _destinationWalletId = w.id;
                  } else {
                    _selectedWalletId = w.id;
                    if (_destinationWalletId == w.id) {
                      _destinationWalletId = wallets
                          .where((other) => other.id != w.id)
                          .firstOrNull
                          ?.id;
                    }
                  }
                });
                Navigator.of(ctx).pop();
              },
              child: Text(
                '${w.name} (${CurrencyFormatter.formatRupiah(w.currentBalance)})',
              ),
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

  Future<void> _pickMoreCategory(List<Category> categories) async {
    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: Text(ctx.tr('Pilih Kategori', 'Select Category')),
        actions: [
          for (final cat in categories)
            CupertinoActionSheetAction(
              onPressed: () {
                setState(() => _selectedCategoryId = cat.id);
                Navigator.of(ctx).pop();
              },
              child: Text(ctx.categoryLabel(cat.name)),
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

  Future<void> _save(
    List<Wallet> wallets,
    List<Category> categories,
  ) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final amount = _baseIdrAmount;
    if (_enteredDisplayAmount <= 0 || amount <= 0) {
      ZetraxToast.show(
        context,
        message: context.tr(
          'Masukkan nominal lebih dari 0',
          'Enter an amount greater than 0',
        ),
        type: ZetraxToastType.warning,
      );
      return;
    }

    if (_currentType == 'transfer' &&
        !requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Transfer antar dompet', 'Wallet transfer'),
        )) {
      return;
    }

    var srcWallet = wallets
            .where((w) => w.id == _selectedWalletId)
            .firstOrNull ??
        wallets.firstOrNull;
    if (srcWallet == null && _currentType != 'transfer') {
      // Guest / clean-slate mode: auto-create a clean Rp 0 cash wallet on first transaction.
      srcWallet = await ref.read(financeRepositoryProvider).createWallet(
            name: 'Tunai',
            type: 'cash',
            iconSymbol: 'banknote.fill',
            colorValue: 0xFF136F46,
            initialBalance: 0,
            isDefault: true,
          );
      if (!mounted) return;
    }
    if (srcWallet == null) {
      ZetraxToast.show(
        context,
        message: context.tr(
          'Buat dompet terlebih dahulu di tab Dompet',
          'Create a wallet first in the Wallets tab',
        ),
        type: ZetraxToastType.warning,
      );
      return;
    }
    final resolvedSrcWallet = srcWallet;

    // Prevent negative wallet balance on expense or transfer!
    if (_currentType == 'expense' || _currentType == 'transfer') {
      var availableBalance = resolvedSrcWallet.currentBalance;
      if (_isEditing) {
        final prev = widget.editingTransaction!.transaction;
        if (prev.walletId == resolvedSrcWallet.id) {
          if (prev.type == 'expense') {
            availableBalance += prev.amount;
          } else if (prev.type == 'transfer') {
            availableBalance += prev.amount + prev.adminFee;
          }
        }
      }

      if (amount > availableBalance) {
        HapticFeedback.heavyImpact();
        final msg = context.tr(
          'Saldo tidak cukup. Saldo ${resolvedSrcWallet.name} saat ini ${CurrencyFormatter.formatRupiah(availableBalance)}.',
          'Insufficient balance. ${resolvedSrcWallet.name} current balance is ${CurrencyFormatter.formatRupiah(availableBalance)}.',
        );
        setState(() => _balanceError = msg);
        ZetraxToast.show(
          context,
          message: context.tr('Saldo tidak cukup', 'Insufficient balance'),
          type: ZetraxToastType.error,
        );
        return;
      }
    }

    String? destId = _destinationWalletId;
    if (_currentType == 'transfer') {
      destId ??=
          wallets.where((w) => w.id != resolvedSrcWallet.id).firstOrNull?.id;
      if (destId == null || destId == resolvedSrcWallet.id) {
        ZetraxToast.show(
          context,
          message: context.tr(
            'Pilih dompet tujuan yang berbeda',
            'Select a different destination wallet',
          ),
          type: ZetraxToastType.warning,
        );
        return;
      }
    }

    final selectedCat = _currentType == 'transfer'
        ? null
        : (categories
                .where((c) => c.id == _selectedCategoryId)
                .firstOrNull ??
            categories.firstOrNull);

    final fallbackTitle = _currentType == 'transfer'
        ? 'Transfer saldo'
        : (selectedCat?.name ??
            (_currentType == 'income' ? 'Pemasukan' : 'Pengeluaran'));
    final effectiveTitle =
        _titleText.trim().isNotEmpty ? _titleText.trim() : fallbackTitle;

    setState(() => _saving = true);
    try {
      final repo = ref.read(financeRepositoryProvider);
      if (_isEditing) {
        await repo.updateTransaction(
          id: widget.editingTransaction!.transaction.id,
          type: _currentType,
          amount: amount,
          walletId: srcWallet.id,
          destinationWalletId: _currentType == 'transfer' ? destId : null,
          categoryId: selectedCat?.id,
          title: effectiveTitle,
          note: _noteText,
          occurredAt: _selectedDate,
        );
      } else {
        await repo.addTransaction(
          type: _currentType,
          amount: amount,
          walletId: srcWallet.id,
          destinationWalletId: _currentType == 'transfer' ? destId : null,
          categoryId: selectedCat?.id,
          title: effectiveTitle,
          note: _noteText,
          occurredAt: _selectedDate,
          source: _source,
        );
      }
      HapticFeedback.mediumImpact();
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final catType = _currentType == 'income' ? 'income' : 'expense';
    final categories =
        ref.watch(categoriesByTypeProvider(catType)).asData?.value ??
            const <Category>[];

    // Match spoken/OCR wallet hint when provided (e.g. "GoPay" -> GoPay wallet)
    if (_selectedWalletId == null && widget.prefill?.walletHint != null) {
      final hint = widget.prefill!.walletHint!.trim().toLowerCase();
      final matched = wallets
          .where((w) => w.name.toLowerCase().contains(hint))
          .firstOrNull;
      if (matched != null) {
        _selectedWalletId = matched.id;
      }
    }

    // Ensure sensible defaults
    final activeWallet = wallets
            .where((w) => w.id == _selectedWalletId)
            .firstOrNull ??
        wallets.firstOrNull;
    _selectedWalletId ??= activeWallet?.id;

    if (_currentType == 'transfer') {
      if (_destinationWalletId == null ||
          _destinationWalletId == activeWallet?.id) {
        _destinationWalletId =
            wallets.where((w) => w.id != activeWallet?.id).firstOrNull?.id;
      }
    } else if (_selectedCategoryId == null ||
        !categories.any((cat) => cat.id == _selectedCategoryId)) {
      _selectedCategoryId = categories.firstOrNull?.id;
    }

    final destWallet = wallets
        .where((w) => w.id == _destinationWalletId)
        .firstOrNull;

    final amountHeaderLabel = switch (_currentType) {
      'income' => context.tr('JUMLAH PEMASUKAN', 'INCOME AMOUNT'),
      'transfer' => context.tr('JUMLAH TRANSFER', 'TRANSFER AMOUNT'),
      _ => context.tr('JUMLAH PENGELUARAN', 'EXPENSE AMOUNT'),
    };

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final activeCurr = CurrencyFormatter.activeCurrency;

    return Container(
      constraints: BoxConstraints(
        maxHeight: screenHeight * 0.90,
      ),
      decoration: BoxDecoration(
        color: c.background,
        borderRadius: AppSpacing.brSheet,
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenPadding,
        14,
        AppSpacing.screenPadding,
        viewInsets + (bottomSafe > 0 ? bottomSafe : 16),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sheet grabber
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
          const SizedBox(height: 12),
          // Header: Batal + Title
          Row(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Navigator.of(context).pop(false),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
                  child: Text(
                    context.tr('Batal', 'Cancel'),
                    style: AppTypography.body.copyWith(color: c.brand),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _isEditing
                      ? context.tr('Edit transaksi', 'Edit transaction')
                      : context.tr('Tambah transaksi', 'Add transaction'),
                  textAlign: TextAlign.center,
                  style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                ),
              ),
              const SizedBox(width: 44),
            ],
          ),
          const SizedBox(height: 14),
          // Native Segmented Control: Pemasukan | Pengeluaran | Transfer
          AdaptiveSegmentedControl(
            labels: [
              context.tr('Pemasukan', 'Income'),
              context.tr('Pengeluaran', 'Expense'),
              'Transfer',
            ],
            selectedIndex: _typeIndex,
            onValueChanged: (index) {
              if (index == 2 &&
                  !requireLoginForFeature(
                    context,
                    ref,
                    featureName: context.tr(
                      'Transfer antar dompet',
                      'Wallet transfer',
                    ),
                  )) {
                return;
              }
              HapticFeedback.selectionClick();
              setState(() {
                _balanceError = null;
                _typeIndex = index;
                _selectedCategoryId = null;
              });
            },
          ),
          const SizedBox(height: 16),
          Flexible(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$amountHeaderLabel (${activeCurr.code})',
                    style: AppTypography.caption.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppSpacing.brCard,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Text(
                          activeCurr.symbol.trim(),
                          style: AppTypography.title1.copyWith(
                            color: _enteredDisplayAmount == 0
                                ? c.muted
                                : c.brand,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('tx_amount_input'),
                            controller: _amountCtrl,
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: _allowDecimals,
                            ),
                            textInputAction: TextInputAction.done,
                            inputFormatters: [
                              CurrencyThousandInputFormatter(
                                allowDecimalsOverride: _allowDecimals,
                              ),
                            ],
                            style: AppTypography.largeTitle.tabular.copyWith(
                              color: c.brand,
                            ),
                            decoration: InputDecoration(
                              hintText: '0',
                              hintStyle: AppTypography.largeTitle.tabular
                                  .copyWith(color: c.muted),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 8,
                              ),
                            ),
                            onChanged: (_) => setState(() {
                              _balanceError = null;
                            }),
                          ),
                        ),
                        if (_amountCtrl.text.isNotEmpty)
                          GestureDetector(
                            onTap: () => setState(() {
                              _amountCtrl.clear();
                              _balanceError = null;
                            }),
                            child: Icon(
                              CupertinoIcons.clear_circled_solid,
                              size: 20,
                              color: c.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (_enteredDisplayAmount > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      CurrencyFormatter.activeCurrencyCode == 'IDR'
                          ? CurrencyFormatter.formatRupiah(_baseIdrAmount)
                          : '${CurrencyFormatter.formatCurrencyValue(_enteredDisplayAmount, symbol: activeCurr.symbol, decimals: _allowDecimals ? 2 : 0, thousandSeparator: activeCurr.separator)}  •  ≈ ${CurrencyFormatter.formatRupiah(_baseIdrAmount, currencyCode: 'IDR')}',
                      style: AppTypography.caption.tabular.copyWith(
                        color: c.muted,
                      ),
                    ),
                  ],
                  if (_balanceError != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: c.expense.withValues(alpha: 0.12),
                        borderRadius: AppSpacing.brCompact,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            CupertinoIcons.exclamationmark_circle,
                            size: 18,
                            color: c.expense,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _balanceError!,
                              style: AppTypography.footnote.copyWith(
                                color: c.expense,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    _currentType == 'transfer'
                        ? context.tr('Dompet tujuan', 'Destination wallet')
                        : context.tr('Kategori', 'Category'),
                    style: AppTypography.bodyEmphasized.copyWith(color: c.ink),
                  ),
                  const SizedBox(height: 10),
                  if (_currentType == 'transfer')
                    _buildDestinationWalletsRow(wallets, activeWallet)
                  else
                    _buildCategoriesRow(categories),
                  const SizedBox(height: 14),
                  // Details grouped card (`Rincian transaksi`)
                  Container(
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: AppSpacing.brCard,
                    ),
                    child: Column(
                      children: [
                        _DetailFormRow(
                          icon: AdaptiveIcons.resolve('wallet.pass'),
                          label: _currentType == 'transfer'
                              ? context.tr('Dari dompet', 'From wallet')
                              : context.tr('Dompet', 'Wallet'),
                          value: _currentType == 'transfer'
                              ? '${activeWallet?.name ?? '-'} \u2192 ${destWallet?.name ?? '-'}'
                              : (activeWallet?.name ??
                                  context.tr('Tunai (Otomatis)', 'Cash (Auto)')),
                          onTap: () =>
                              _pickWallet(wallets, isDestination: false),
                        ),
                        Divider(height: 1, indent: 48, color: c.divider),
                        _DetailFormRow(
                          icon: AdaptiveIcons.resolve('calendar'),
                          label: context.tr('Tanggal', 'Date'),
                          value: DateFormatter.formatShortDate(_selectedDate),
                          onTap: _pickDate,
                        ),
                        Divider(height: 1, indent: 48, color: c.divider),
                        _DetailFormRow(
                          icon: AdaptiveIcons.resolve('folder'),
                          label: context.tr('Catatan', 'Note'),
                          value: _titleText.isNotEmpty
                              ? _titleText
                              : (_noteText.isNotEmpty
                                  ? _noteText
                                  : context.tr(
                                      'Tambah catatan…',
                                      'Add a note…',
                                    )),
                          isPlaceholder:
                              _titleText.isEmpty && _noteText.isEmpty,
                          onTap: _editNoteAndTitle,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Primary Save Capsule Button
          InteractiveTapScale(
            onTap: _saving ? null : () => _save(wallets, categories),
            child: Container(
              height: 50,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _saving ? c.muted.withValues(alpha: 0.4) : c.brand,
                borderRadius: BorderRadius.circular(25),
              ),
              child: Text(
                _saving
                    ? context.tr('Menyimpan...', 'Saving...')
                    : (_isEditing
                        ? context.tr('Simpan perubahan', 'Save changes')
                        : context.tr('Simpan', 'Save')),
                style: AppTypography.bodyEmphasized.copyWith(
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoriesRow(List<Category> categories) {
    final c = context.colors;
    final quickItems = categories.take(3).toList();
    final isOverflowSelected = _selectedCategoryId != null &&
        !quickItems.any((cat) => cat.id == _selectedCategoryId);

    return Row(
      children: [
        for (var i = 0; i < quickItems.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _QuickTileCard(
              label: context.categoryLabel(quickItems[i].name).split(' ').first,
              icon: AdaptiveIcons.resolve(quickItems[i].iconSymbol),
              selected: quickItems[i].id == _selectedCategoryId,
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedCategoryId = quickItems[i].id);
              },
            ),
          ),
        ],
        const SizedBox(width: 10),
        Expanded(
          child: _QuickTileCard(
            label: isOverflowSelected
                ? (context
                        .categoryLabel(
                          categories
                                  .where((e) => e.id == _selectedCategoryId)
                                  .firstOrNull
                                  ?.name ??
                              context.tr('Lainnya', 'More'),
                        )
                        .split(' ')
                        .first)
                : context.tr('Lainnya', 'More'),
            icon: AdaptiveIcons.resolve('plus.circle.fill'),
            selected: isOverflowSelected,
            accentIconColor: c.brand,
            onTap: () => _pickMoreCategory(categories),
          ),
        ),
      ],
    );
  }

  Widget _buildDestinationWalletsRow(
    List<Wallet> wallets,
    Wallet? sourceWallet,
  ) {
    final candidates = wallets.take(4).toList();
    return Row(
      children: [
        for (var i = 0; i < candidates.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _QuickTileCard(
              label: candidates[i].name.split(' ').first,
              icon: AdaptiveIcons.resolve(candidates[i].iconSymbol),
              selected: candidates[i].id == _destinationWalletId,
              disabled: candidates[i].id == sourceWallet?.id,
              onTap: () {
                if (candidates[i].id == sourceWallet?.id) return;
                HapticFeedback.selectionClick();
                setState(() => _destinationWalletId = candidates[i].id);
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickTileCard extends StatelessWidget {
  const _QuickTileCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.accentIconColor,
    this.disabled = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentIconColor;
  final bool disabled;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final bg = selected ? c.brand : c.surface;
    final fg = selected ? Colors.white : c.ink;

    return Opacity(
      opacity: disabled ? 0.4 : 1.0,
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 76,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: AppSpacing.brCompact,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? Colors.white : (accentIconColor ?? c.brand),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTypography.caption.copyWith(color: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailFormRow extends StatelessWidget {
  const _DetailFormRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
    this.isPlaceholder = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool isPlaceholder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      onTap: onTap,
      borderRadius: AppSpacing.brCard,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: c.muted),
              const SizedBox(width: 12),
              SizedBox(
                width: 96,
                child: Text(
                  label,
                  style: AppTypography.subheadline.copyWith(color: c.muted),
                ),
              ),
              Expanded(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.subheadline.copyWith(
                    color: isPlaceholder ? c.muted : c.ink,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: c.muted.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
