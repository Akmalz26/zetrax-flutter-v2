import 'dart:convert';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Halaman Ekspor & Impor Data Aplikasi (Cadangan JSON + Laporan PDF/CSV).
class DataTransferScreen extends ConsumerStatefulWidget {
  const DataTransferScreen({super.key});

  @override
  ConsumerState<DataTransferScreen> createState() => _DataTransferScreenState();
}

class _DataTransferScreenState extends ConsumerState<DataTransferScreen> {
  bool _busyExport = false;
  bool _busyImport = false;

  Future<void> _exportBackupJson() async {
    if (_busyExport) return;
    HapticFeedback.mediumImpact();
    setState(() => _busyExport = true);
    try {
      final db = ref.read(zetraxDatabaseProvider);
      final service = ref.read(appBackupServiceProvider);
      await service.exportAndShare(db);
      if (mounted) {
        ZetraxToast.show(
          context,
          message: 'Cadangan JSON berhasil dibuat & siap dibagikan.',
          type: ZetraxToastType.success,
        );
      }
    } catch (e) {
      if (mounted) {
        ZetraxToast.show(
          context,
          message: 'Gagal mengekspor data: $e',
          type: ZetraxToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busyExport = false);
    }
  }

  Future<void> _importBackupJson() async {
    if (_busyImport) return;
    HapticFeedback.selectionClick();
    setState(() => _busyImport = true);

    try {
      final picked = await FilePicker.pickFile(
        dialogTitle: 'Pilih File Cadangan Zetrax (.json)',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (picked == null || !mounted) return;

      final bytes = await picked.readAsBytes();
      final rawJson = utf8.decode(bytes);

      final service = ref.read(appBackupServiceProvider);
      final summary = service.inspectBackupJson(rawJson);
      if (!mounted) return;

      final exportedLabel = summary.exportedAt != null
          ? DateFormatter.formatDetailDateTime(summary.exportedAt!)
          : 'Tidak diketahui';

      AdaptiveAlertDialog.show(
        context: context,
        title: 'Pulihkan Cadangan Data?',
        message:
            'Ditemukan ${summary.walletCount} dompet, ${summary.transactionCount} transaksi, ${summary.budgetCount} anggaran, ${summary.goalCount} target, dan ${summary.installmentCount} cicilan (dibuat $exportedLabel).\n\nData lokal saat ini akan digantikan oleh file cadangan ini.',
        actions: [
          AlertAction(
            title: 'Batal',
            style: AlertActionStyle.cancel,
            onPressed: () {},
          ),
          AlertAction(
            title: 'Impor & Pulihkan',
            style: AlertActionStyle.primary,
            onPressed: () async {
              try {
                final db = ref.read(zetraxDatabaseProvider);
                await service.importBackupJson(db, rawJson);
                ref.invalidate(dashboardSnapshotProvider);
                ref.invalidate(walletsProvider);
                ref.invalidate(allWalletsProvider);
                ref.invalidate(filteredTransactionsProvider);
                ref.invalidate(budgetProgressProvider);
                ref.invalidate(savingGoalsProvider);
                ref.invalidate(installmentsProvider);
                ref.read(supabaseSyncServiceProvider).scheduleBackgroundPush();
                HapticFeedback.mediumImpact();
                if (mounted) {
                  ZetraxToast.show(
                    context,
                    message:
                        'Berhasil memulihkan ${summary.transactionCount} transaksi & ${summary.walletCount} dompet!',
                    type: ZetraxToastType.success,
                  );
                }
              } catch (err) {
                if (mounted) {
                  ZetraxToast.show(
                    context,
                    message: 'Gagal mengimpor data: $err',
                    type: ZetraxToastType.error,
                  );
                }
              }
            },
          ),
        ],
      );
    } catch (e) {
      if (mounted) {
        ZetraxToast.show(
          context,
          message: e.toString().replaceFirst('FormatException: ', ''),
          type: ZetraxToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busyImport = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final wallets = ref.watch(allWalletsProvider).asData?.value ?? const [];
    final snap = ref.watch(dashboardSnapshotProvider).asData?.value;
    final budgets = ref.watch(budgetProgressProvider).asData?.value ?? const [];
    final goals = ref.watch(savingGoalsProvider).asData?.value ?? const [];
    final installments =
        ref.watch(installmentsProvider).asData?.value ?? const [];

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Ekspor & Impor Data', 'Export & Import Data'),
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
          StaggeredEntrance(
            index: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.brand,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(
                      'Ringkasan Data Tersimpan',
                      'Stored Data Summary',
                    ),
                    style: AppTypography.bodyEmphasized.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    context.tr(
                      '${wallets.length} dompet • ${snap?.recentTransactions.length ?? 0}+ transaksi • ${budgets.length} anggaran • ${goals.length} target • ${installments.length} cicilan',
                      '${wallets.length} wallets • ${snap?.recentTransactions.length ?? 0}+ transactions • ${budgets.length} budgets • ${goals.length} goals • ${installments.length} installments',
                    ),
                    style: AppTypography.footnote.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          StaggeredEntrance(
            index: 1,
            child: Container(
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _TransferActionRow(
                    icon: CupertinoIcons.square_arrow_up,
                    title: context.tr(
                      'Ekspor Cadangan Data (.json)',
                      'Export Data Backup (.json)',
                    ),
                    subtitle: context.tr(
                      'Simpan seluruh dompet, transaksi, anggaran, target & cicilan ke berkas JSON.',
                      'Save all wallets, transactions, budgets, goals & installments to a JSON file.',
                    ),
                    loading: _busyExport,
                    onTap: _exportBackupJson,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 18,
                    color: c.divider,
                  ),
                  _TransferActionRow(
                    icon: CupertinoIcons.square_arrow_down,
                    title: context.tr(
                      'Impor & Pulihkan Data (.json)',
                      'Import & Restore Data (.json)',
                    ),
                    subtitle: context.tr(
                      'Pilih berkas cadangan Zetrax (.json) untuk memulihkan seluruh catatan Anda.',
                      'Pick a Zetrax backup (.json) file to restore all your records.',
                    ),
                    loading: _busyImport,
                    onTap: _importBackupJson,
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 18,
                    color: c.divider,
                  ),
                  _TransferActionRow(
                    icon: CupertinoIcons.doc_text,
                    title: context.tr(
                      'Ekspor Laporan PDF / CSV / Excel',
                      'Export PDF / CSV / Excel Reports',
                    ),
                    subtitle: context.tr(
                      'Unduh ringkasan laporan keuangan siap cetak atau olah di spreadsheet.',
                      'Download print-ready financial summaries or spreadsheet data.',
                    ),
                    loading: false,
                    onTap: () => context.push('/reports'),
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

class _TransferActionRow extends StatelessWidget {
  const _TransferActionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool loading;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InteractiveTapScale(
      pressedScale: 0.985,
      onTap: loading ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.ink),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.body.copyWith(
                      color: c.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTypography.caption.copyWith(
                      color: c.muted,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (loading)
              const CupertinoActivityIndicator(radius: 9)
            else
              Icon(CupertinoIcons.chevron_right, size: 16, color: c.muted),
          ],
        ),
      ),
    );
  }
}
