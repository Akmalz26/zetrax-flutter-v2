import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:csv/csv.dart';
import 'package:drift/drift.dart' show OrderingTerm;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/l10n/app_l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/local/app_database.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/zetrax_toast.dart';

enum ExportFormatType { pdf, csv, excel }

/// Laporan & Export Keuangan (`PRD.md` §6.10):
/// Filter berdasarkan periode, jenis transaksi, dan dompet; ekspor ke PDF visual,
/// CSV standar, dan Excel (UTF-8 BOM) lalu bagikan lewat native Share Sheet.
class ExportReportScreen extends ConsumerStatefulWidget {
  const ExportReportScreen({super.key});

  @override
  ConsumerState<ExportReportScreen> createState() => _ExportReportScreenState();
}

class _ExportReportScreenState extends ConsumerState<ExportReportScreen> {
  int _periodIdx = 0; // 0: Bulan Ini, 1: 7 Hari, 2: Semua
  int _typeIdx = 0; // 0: Semua, 1: Pemasukan, 2: Pengeluaran
  String? _selectedWalletId; // null = Semua Dompet
  bool _isExporting = false;

  List<Transaction> _filterRows(List<Transaction> all) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    return all.where((tx) {
      if (_periodIdx == 0) {
        if (tx.occurredAt.year != now.year || tx.occurredAt.month != now.month) {
          return false;
        }
      } else if (_periodIdx == 1) {
        final sevenDaysAgo = today.subtract(const Duration(days: 6));
        if (tx.occurredAt.isBefore(sevenDaysAgo)) return false;
      }

      if (_typeIdx == 1 && tx.type != 'income') return false;
      if (_typeIdx == 2 && tx.type != 'expense') return false;

      if (_selectedWalletId != null &&
          tx.walletId != _selectedWalletId &&
          tx.destinationWalletId != _selectedWalletId) {
        return false;
      }
      return true;
    }).toList();
  }

  String _periodTitle() {
    final now = DateTime.now();
    return switch (_periodIdx) {
      0 => DateFormatter.formatMonthYear(now),
      1 => AppL10n.tr('7 Hari Terakhir', 'Last 7 Days'),
      _ => AppL10n.tr('Seluruh Riwayat', 'All History'),
    };
  }

  Future<void> _exportAndShare(
    ExportFormatType format,
    BuildContext buttonContext,
  ) async {
    if (_isExporting) return;
    HapticFeedback.mediumImpact();
    setState(() => _isExporting = true);

    try {
      final db = ref.read(zetraxDatabaseProvider);
      final allTxs = await (db.select(db.transactions)
            ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
          .get();
      final walletsMap = {
        for (final w in await db.select(db.wallets).get()) w.id: w.name,
      };
      final catsMap = {
        for (final c in await db.select(db.categories).get()) c.id: c.name,
      };

      final rows = _filterRows(allTxs);
      final tempDir = await getTemporaryDirectory();
      final stamp = DateTime.now().millisecondsSinceEpoch;
      late final File outFile;
      late final String mimeType;

      if (format == ExportFormatType.pdf) {
        final pdfBytes = await _buildPdfBytes(
          rows: rows,
          walletsMap: walletsMap,
          catsMap: catsMap,
          periodLabel: _periodTitle(),
        );
        outFile = File('${tempDir.path}/Laporan_Zetrax_$stamp.pdf');
        await outFile.writeAsBytes(pdfBytes, flush: true);
        mimeType = 'application/pdf';
      } else {
        final tableRows = <List<dynamic>>[
          [
            'Tanggal',
            'Judul',
            'Jenis',
            'Kategori',
            'Dompet',
            'Nominal (IDR)',
            'Catatan',
            'Sumber',
          ],
          for (final t in rows)
            [
              t.occurredAt.toIso8601String().split('T').first,
              t.title,
              t.type,
              catsMap[t.categoryId] ?? (t.type == 'transfer' ? 'Transfer' : '-'),
              walletsMap[t.walletId] ?? '-',
              t.type == 'expense' ? -t.amount : t.amount,
              t.note,
              t.source,
            ],
        ];
        final encoded = format == ExportFormatType.excel
            ? excel.encode(tableRows)
            : csv.encode(tableRows);
        final suffix = format == ExportFormatType.excel ? 'excel.csv' : 'csv';
        outFile = File('${tempDir.path}/Laporan_Zetrax_${stamp}_$suffix');
        await outFile.writeAsString(encoded, flush: true);
        mimeType = 'text/csv';
      }

      if (!buttonContext.mounted) return;
      final renderBox = buttonContext.findRenderObject() as RenderBox?;
      final shareOrigin = renderBox != null
          ? renderBox.localToGlobal(Offset.zero) & renderBox.size
          : const Rect.fromLTWH(0, 0, 100, 100);

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(outFile.path, mimeType: mimeType)],
          subject:
              '${AppL10n.tr('Laporan Keuangan Zetrax', 'Zetrax Financial Report')} — ${_periodTitle()}',
          sharePositionOrigin: shareOrigin,
        ),
      );
    } catch (e) {
      if (mounted) {
        ZetraxToast.show(
          context,
          message: 'Gagal mengekspor laporan: $e',
          type: ZetraxToastType.error,
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  Future<List<int>> _buildPdfBytes({
    required List<Transaction> rows,
    required Map<String, String> walletsMap,
    required Map<String, String> catsMap,
    required String periodLabel,
  }) async {
    var totalIncome = 0;
    var totalExpense = 0;
    final byCategory = <String, int>{};

    for (final t in rows) {
      if (t.type == 'income') totalIncome += t.amount;
      if (t.type == 'expense') {
        totalExpense += t.amount;
        final cat = catsMap[t.categoryId] ?? 'Lainnya';
        byCategory[cat] = (byCategory[cat] ?? 0) + t.amount;
      }
    }
    final net = totalIncome - totalExpense;
    final sortedCats = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final doc = pw.Document();
    const brandGreen = PdfColor.fromInt(0xFF136F46);
    const softMint = PdfColor.fromInt(0xFFE8F4EE);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: brandGreen,
              borderRadius: pw.BorderRadius.circular(12),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'ZETRAX • LAPORAN KEUANGAN PRIBADI',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 4),
                    pw.Text(
                      'Periode: $periodLabel',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 18,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.Text(
                  'Total Transaksi: ${rows.length}',
                  style: const pw.TextStyle(
                    color: PdfColors.white,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          pw.Row(
            children: [
              _pdfMetricBox(
                'Total Pemasukan',
                CurrencyFormatter.formatRupiah(totalIncome),
                softMint,
              ),
              pw.SizedBox(width: 10),
              _pdfMetricBox(
                'Total Pengeluaran',
                CurrencyFormatter.formatRupiah(totalExpense),
                softMint,
              ),
              pw.SizedBox(width: 10),
              _pdfMetricBox(
                'Selisih Bersih',
                CurrencyFormatter.formatSignedRupiah(net),
                softMint,
              ),
            ],
          ),
          if (sortedCats.isNotEmpty) ...[
            pw.SizedBox(height: 20),
            pw.Text(
              'Ringkasan Kategori Pengeluaran Terbesar',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.TableHelper.fromTextArray(
              headerDecoration: const pw.BoxDecoration(color: softMint),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                fontSize: 10,
              ),
              cellStyle: const pw.TextStyle(fontSize: 10),
              headers: const ['Kategori', 'Total Pengeluaran', 'Porsi'],
              data: [
                for (final e in sortedCats.take(8))
                  [
                    e.key,
                    CurrencyFormatter.formatRupiah(e.value),
                    totalExpense > 0
                        ? '${((e.value / totalExpense) * 100).toStringAsFixed(1)}%'
                        : '0%',
                  ],
              ],
            ),
          ],
          pw.SizedBox(height: 20),
          pw.Text(
            'Rincian Transaksi',
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.TableHelper.fromTextArray(
            headerDecoration: const pw.BoxDecoration(color: softMint),
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headers: const [
              'Tanggal',
              'Judul',
              'Kategori',
              'Dompet',
              'Nominal',
            ],
            data: [
              for (final t in rows.take(200))
                [
                  DateFormatter.formatShortDate(t.occurredAt),
                  t.title,
                  catsMap[t.categoryId] ?? t.type,
                  walletsMap[t.walletId] ?? '-',
                  t.type == 'expense'
                      ? '-${CurrencyFormatter.formatRupiah(t.amount)}'
                      : CurrencyFormatter.formatRupiah(t.amount),
                ],
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _pdfMetricBox(String label, String value, PdfColor bg) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(12),
        decoration: pw.BoxDecoration(
          color: bg,
          borderRadius: pw.BorderRadius.circular(8),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;
    final wallets = ref.watch(walletsProvider).asData?.value ?? const <Wallet>[];
    final db = ref.watch(zetraxDatabaseProvider);

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Laporan & Export', 'Reports & Export'),
        useNativeToolbar: true,
      ),
      body: FutureBuilder<List<Transaction>>(
        future: (db.select(db.transactions)
              ..orderBy([(t) => OrderingTerm.desc(t.occurredAt)]))
            .get(),
        builder: (context, snap) {
          final allTxs = snap.data ?? const <Transaction>[];
          final filtered = _filterRows(allTxs);
          var inc = 0;
          var exp = 0;
          for (final t in filtered) {
            if (t.type == 'income') inc += t.amount;
            if (t.type == 'expense') exp += t.amount;
          }

          return ListView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              topPad,
              AppSpacing.screenPadding,
              36,
            ),
            children: [
              // Filter Card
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
                      context.tr('FILTER LAPORAN', 'REPORT FILTERS'),
                      style: AppTypography.eyebrow.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('Periode waktu', 'Time period'),
                      style: AppTypography.caption.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 6),
                    AdaptiveSegmentedControl(
                      labels: [
                        context.tr('Bulan Ini', 'This Month'),
                        context.tr('7 Hari', '7 Days'),
                        context.tr('Semua', 'All'),
                      ],
                      selectedIndex: _periodIdx,
                      onValueChanged: (i) => setState(() => _periodIdx = i),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('Jenis transaksi', 'Transaction type'),
                      style: AppTypography.caption.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 6),
                    AdaptiveSegmentedControl(
                      labels: [
                        context.tr('Semua', 'All'),
                        context.tr('Pemasukan', 'Income'),
                        context.tr('Pengeluaran', 'Expense'),
                      ],
                      selectedIndex: _typeIdx,
                      onValueChanged: (i) => setState(() => _typeIdx = i),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      context.tr('Dompet', 'Wallet'),
                      style: AppTypography.caption.copyWith(color: c.muted),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _WalletChip(
                          label: context.tr('Semua Dompet', 'All Wallets'),
                          selected: _selectedWalletId == null,
                          onTap: () => setState(() => _selectedWalletId = null),
                        ),
                        for (final w in wallets)
                          _WalletChip(
                            label: w.name,
                            selected: _selectedWalletId == w.id,
                            onTap: () =>
                                setState(() => _selectedWalletId = w.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Live Summary Preview Card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: AppSpacing.brCard,
                  border: Border.all(color: c.brand.withValues(alpha: 0.16)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            context.tr(
                              'PRATINJAU ISI LAPORAN',
                              'REPORT PREVIEW',
                            ),
                            style:
                                AppTypography.eyebrow.copyWith(color: c.brand),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${filtered.length} ${context.tr('transaksi', 'transactions')}',
                          style: AppTypography.caption.copyWith(color: c.muted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SummaryMetricRow(
                      label: context.tr('Total Pemasukan', 'Total Income'),
                      value: CurrencyFormatter.formatRupiah(inc),
                      valueColor: c.income,
                    ),
                    const SizedBox(height: 8),
                    _SummaryMetricRow(
                      label: context.tr('Total Pengeluaran', 'Total Expense'),
                      value: CurrencyFormatter.formatRupiah(exp),
                      valueColor: c.expense,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Divider(height: 1, color: c.divider),
                    ),
                    _SummaryMetricRow(
                      label:
                          '${context.tr('Selisih Bersih', 'Net Balance')} (${_periodTitle()})',
                      value: CurrencyFormatter.formatSignedRupiah(inc - exp),
                      valueColor: (inc - exp) >= 0 ? c.brand : c.expense,
                      bold: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              Text(
                context.tr('PILIH FORMAT EKSPOR', 'CHOOSE EXPORT FORMAT'),
                style: AppTypography.eyebrow.copyWith(color: c.muted),
              ),
              const SizedBox(height: 10),
              Builder(
                builder: (btnCtx) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 52,
                      child: AdaptiveButton(
                        onPressed: _isExporting
                            ? null
                            : () => _exportAndShare(
                                  ExportFormatType.pdf,
                                  btnCtx,
                                ),
                        label: _isExporting
                            ? context.tr(
                                'Menyiapkan Berkas...',
                                'Preparing File...',
                              )
                            : context.tr(
                                'Bagikan Laporan PDF Visual (.pdf)',
                                'Share Visual PDF Report (.pdf)',
                              ),
                        color: c.brand,
                        textColor: Colors.white,
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: AdaptiveButton(
                              onPressed: _isExporting
                                  ? null
                                  : () => _exportAndShare(
                                        ExportFormatType.csv,
                                        btnCtx,
                                      ),
                              label: 'Export CSV (.csv)',
                              color: c.brandSoft,
                              textColor: c.brand,
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: SizedBox(
                            height: 48,
                            child: AdaptiveButton(
                              onPressed: _isExporting
                                  ? null
                                  : () => _exportAndShare(
                                        ExportFormatType.excel,
                                        btnCtx,
                                      ),
                              label: 'Export Excel',
                              color: c.brandSoft,
                              textColor: c.brand,
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WalletChip extends StatelessWidget {
  const _WalletChip({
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? c.brand : c.surfaceSecondary,
          borderRadius: AppSpacing.brPill,
        ),
        child: Text(
          label,
          style: AppTypography.caption.copyWith(
            color: selected ? Colors.white : c.ink,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

class _SummaryMetricRow extends StatelessWidget {
  const _SummaryMetricRow({
    required this.label,
    required this.value,
    required this.valueColor,
    this.bold = false,
  });

  final String label;
  final String value;
  final Color valueColor;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: (bold
                    ? AppTypography.subheadlineEmphasized
                    : AppTypography.subheadline)
                .copyWith(color: c.ink),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          style: (bold
                  ? AppTypography.bodyEmphasized
                  : AppTypography.subheadlineEmphasized)
              .tabular
              .copyWith(color: valueColor),
        ),
      ],
    );
  }
}
