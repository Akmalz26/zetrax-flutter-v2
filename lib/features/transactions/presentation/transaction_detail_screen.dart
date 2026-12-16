import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/models/finance_models.dart';
import '../../../../shared/providers/app_providers.dart';
import 'transaction_form_sheet.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Transaction Detail Screen matching Figma `10 · Detail transaksi` (`6:2503`).
class TransactionDetailScreen extends ConsumerWidget {
  const TransactionDetailScreen({
    super.key,
    required this.transactionId,
  });

  final String transactionId;

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    EnrichedTransaction item,
  ) async {
    AdaptiveAlertDialog.show(
      context: context,
      title: context.tr('Hapus Transaksi?', 'Delete Transaction?'),
      message: context.tr(
        'Transaksi "${item.transaction.title}" akan dihapus dan saldo dompet akan disesuaikan otomatis.',
        'Transaction "${item.transaction.title}" will be deleted and your wallet balance will adjust automatically.',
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
            final backup = await ref
                .read(financeRepositoryProvider)
                .deleteTransaction(item.transaction.id);
            if (context.mounted) {
              context.pop();
              if (backup != null) {
                ZetraxToast.show(
                  context,
                  message: context.tr('Transaksi dihapus', 'Transaction deleted'),
                  type: ZetraxToastType.info,
                  action: context.tr('Urungkan', 'Undo'),
                  onActionPressed: () {
                    ref
                        .read(financeRepositoryProvider)
                        .restoreTransaction(backup);
                  },
                );
              }
            }
          },
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final detailAsync = ref.watch(transactionDetailProvider(transactionId));
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Detail transaksi', 'Transaction details'),
        useNativeToolbar: true,
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator.adaptive()),
        error: (e, _) => Center(
          child: Text('${context.tr('Gagal memuat', 'Failed to load')}: $e'),
        ),
        data: (item) {
          if (item == null) {
            return Center(
              child: Text(
                context.tr(
                  'Transaksi tidak ditemukan',
                  'Transaction not found',
                ),
                style: AppTypography.body.copyWith(color: c.muted),
              ),
            );
          }

          final tx = item.transaction;
          final typeLabel = item.isIncome
              ? context.tr('Pemasukan', 'Income')
              : (item.isTransfer
                  ? context.tr('Transfer antar dompet', 'Wallet transfer')
                  : context.tr('Pengeluaran', 'Expense'));
          final formattedAmount = CurrencyFormatter.formatRupiah(
            tx.amount,
            showPlus: item.isIncome,
            forceMinus: item.isExpense,
          );

          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              topPad,
              AppSpacing.screenPadding,
              32,
            ),
            children: [
              // Hero Summary Card (`6:4571`)
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppSpacing.brHero,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      typeLabel,
                      style: AppTypography.footnote.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      formattedAmount,
                      style: AppTypography.largeTitle.tabular.copyWith(
                        color: item.isIncome ? c.income : c.ink,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      tx.title,
                      style: AppTypography.title3.copyWith(color: c.ink),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      DateFormatter.formatDetailDateTime(tx.occurredAt),
                      style: AppTypography.subheadline.copyWith(color: c.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Metadata Card (`6:4576`)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppSpacing.brCard,
                ),
                child: Column(
                  children: [
                    _InfoRow(
                      label: context.tr('Kategori', 'Category'),
                      value: item.isTransfer
                          ? context.tr('Transfer saldo', 'Balance transfer')
                          : (item.category != null
                              ? context.categoryLabel(item.category!.name)
                              : '-'),
                    ),
                    const SizedBox(height: 18),
                    _InfoRow(
                      label: context.tr('Dompet', 'Wallet'),
                      value: item.isTransfer
                          ? '${item.wallet.name} \u2192 ${item.destinationWallet?.name ?? '-'}'
                          : item.wallet.name,
                    ),
                    const SizedBox(height: 18),
                    _InfoRow(
                      label: context.tr('Catatan', 'Note'),
                      value: tx.note.isNotEmpty ? tx.note : '-',
                    ),
                    const SizedBox(height: 18),
                    _InfoRow(
                      label: 'Status',
                      value: context.tr('Tersimpan', 'Saved'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Primary Action: Edit transaksi (`6:4585`)
              _CapsuleActionButton(
                label: context.tr('Edit transaksi', 'Edit transaction'),
                backgroundColor: c.brand,
                textColor: Colors.white,
                onTap: () async {
                  final updated = await TransactionFormSheet.show(
                    context,
                    ref,
                    editingTransaction: item,
                  );
                  if (updated == true && context.mounted) {
                    ZetraxToast.show(
                      context,
                      message: context.tr(
                        'Perubahan disimpan',
                        'Changes saved',
                      ),
                      type: ZetraxToastType.success,
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              // Secondary Action: Duplikat (`6:4587`)
              _CapsuleActionButton(
                label: context.tr('Duplikat', 'Duplicate'),
                backgroundColor: c.surface,
                textColor: c.brand,
                onTap: () async {
                  HapticFeedback.lightImpact();
                  final newId = await ref
                      .read(financeRepositoryProvider)
                      .duplicateTransaction(tx.id);
                  if (newId.isNotEmpty && context.mounted) {
                    ZetraxToast.show(
                      context,
                      message: context.tr(
                        'Transaksi berhasil diduplikat',
                        'Transaction duplicated',
                      ),
                      type: ZetraxToastType.success,
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              // Destructive Action: Hapus transaksi (`6:4589`)
              _CapsuleActionButton(
                label: context.tr('Hapus transaksi', 'Delete transaction'),
                backgroundColor: c.surface,
                textColor: c.expense,
                onTap: () => _confirmDelete(context, ref, item),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 115,
          child: Text(
            label,
            style: AppTypography.subheadline.copyWith(color: c.muted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: AppTypography.subheadline.copyWith(color: c.ink),
          ),
        ),
      ],
    );
  }
}

class _CapsuleActionButton extends StatelessWidget {
  const _CapsuleActionButton({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    required this.onTap,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text(
          label,
          style: AppTypography.bodyEmphasized.copyWith(color: textColor),
        ),
      ),
    );
  }
}
