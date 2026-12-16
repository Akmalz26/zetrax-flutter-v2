import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/zetrax_brand_logo.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Pusat Bantuan & FAQ Interaktif Zetrax.
class HelpCenterScreen extends StatelessWidget {
  const HelpCenterScreen({super.key});

  static const _faqs = <({String q, String a})>[
    (
      q: 'Bagaimana cara mencatat transaksi cepat dengan Suara?',
      a: 'Ketuk tombol (+) di kanan bawah lalu pilih "Suara", atau ketuk ikon mikrofon di kolom pencarian Transaksi. Ucapkan transaksi dalam Bahasa Indonesia (mis. "Beli kopi 28 ribu pakai GoPay") dan konfirmasi hasilnya sebelum disimpan.',
    ),
    (
      q: 'Apa perbedaan Mode Guest dan Akun Terdaftar?',
      a: 'Mode Guest dimulai dengan data bersih kosong dan dapat langsung mencoba transaksi Manual serta Suara. Masuk atau daftar akun gratis untuk membuka Asisten AI, Scan Struk, Multi-Dompet, Anggaran, Target, Cicilan, Audit Login, dan sinkronisasi cloud otomatis.',
    ),
    (
      q: 'Bagaimana cara memindahkan data ke perangkat baru?',
      a: 'Masuk dengan akun Zetrax untuk sinkronisasi otomatis lewat cloud Supabase, atau gunakan menu Pengaturan → Ekspor Data → Ekspor & Impor Data (.json) untuk menyimpan dan memulihkan cadangan lokal.',
    ),
    (
      q: 'Bagaimana mengaktifkan Face ID atau Sidik Jari?',
      a: 'Buka Pengaturan → Keamanan → Kunci dengan Biometrik. Jika perangkat mendukung Face ID atau Touch ID/Sidik Jari, Zetrax akan memverifikasi biometrik Anda sebelum mengaktifkannya.',
    ),
    (
      q: 'Bagaimana cara mengganti mata uang dan tema warna?',
      a: 'Buka Pengaturan → Umum → Mata uang untuk memilih IDR, USD, SGD, MYR, EUR, JPY, GBP, atau AUD. Untuk mengganti tampilan, buka Pengaturan → Tampilan → Tema aplikasi & Tema warna (16 warna solid).',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Bantuan', 'Help'),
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
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: c.brandSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      CupertinoIcons.question_circle,
                      color: c.brand,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(
                            'Pusat Bantuan Zetrax',
                            'Zetrax Help Center',
                          ),
                          style: AppTypography.bodyEmphasized.copyWith(
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          context.tr(
                            'Jawaban cepat seputar fitur & keamanan akun Anda.',
                            'Quick answers about features & account security.',
                          ),
                          style: AppTypography.caption.copyWith(color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          for (var i = 0; i < _faqs.length; i++) ...[
            if (i > 0) const SizedBox(height: 12),
            StaggeredEntrance(
              index: i + 1,
              child: Material(
                color: c.surface,
                borderRadius: BorderRadius.circular(22),
                clipBehavior: Clip.antiAlias,
                child: AdaptiveExpansionTile(
                  title: Text(
                    _faqs[i].q,
                    style: AppTypography.subheadlineEmphasized.copyWith(
                      color: c.ink,
                    ),
                  ),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text(
                        _faqs[i].a,
                        style: AppTypography.footnote.copyWith(
                          color: c.muted,
                          height: 1.48,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Layar Kebijakan Privasi (UU PDP) & Syarat Layanan Zetrax.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    required this.isPrivacyPolicy,
  });

  final bool isPrivacyPolicy;

  static const _privacySections = <({String heading, String body})>[
    (
      heading: '1. Prinsip Privasi & Kepatuhan UU PDP',
      body:
          'Zetrax menghormati privasi data keuangan pribadi Anda sesuai Undang-Undang Perlindungan Data Pribadi (UU PDP). Seluruh pencatatan transaksi, dompet, anggaran, target, dan cicilan disimpan terenkripsi dan hanya dapat diakses oleh pemilik akun.',
    ),
    (
      heading: '2. Penyimpanan Lokal & Cloud Supabase (RLS)',
      body:
          'Secara default data disimpan pada basis data lokal perangkat. Saat Anda masuk ke akun Cloud, sinkronisasi dilindungi kebijakan Row Level Security (RLS) berbasis identitas akun sehingga pengguna lain maupun pihak luar tidak dapat melihat data Anda.',
    ),
    (
      heading: '3. Pemrosesan Asisten AI & Suara',
      body:
          'Permintaan Asisten AI dan ekstraksi transaksi suara dikirim melalui Edge Function terenkripsi hanya dengan ringkasan angka terstruktur (tanpa membagikan kata sandi, PIN, atau data sensitif yang tidak diperlukan).',
    ),
    (
      heading: '4. Hak Ekspor & Penghapusan Permanen',
      body:
          'Anda memegang kendali penuh atas data Anda: Anda dapat mengekspor seluruh cadangan data dalam format JSON/PDF/CSV, mengosongkan data lokal, atau menghapus akun secara permanen kapan saja melalui menu Pengaturan → Ekspor Data.',
    ),
  ];

  static const _termsSections = <({String heading, String body})>[
    (
      heading: '1. Ruang Lingkup Layanan',
      body:
          'Zetrax adalah aplikasi manajemen keuangan pribadi untuk mencatat pemasukan, pengeluaran, dompet, anggaran, target tabungan, dan cicilan. Zetrax bukan lembaga perbankan, penasihat investasi berlisensi, maupun konsultan pajak resmi.',
    ),
    (
      heading: '2. Keamanan Akun & Perangkat',
      body:
          'Anda bertanggung jawab menjaga kerahasiaan kata sandi, kode OTP 6 digit, PIN aplikasi, dan akses biometrik pada perangkat Anda. Anda dapat memantau perangkat yang pernah masuk melalui menu Keamanan → Audit Trail Login.',
    ),
    (
      heading: '3. Akurasi Ekstraksi AI & Konfirmasi Pengguna',
      body:
          'Hasil ekstraksi dari fitur Suara AI, Scan Struk, maupun ringkasan Asisten AI bersifat membantu dan wajib diperiksa kembali oleh pengguna sebelum disimpan atau dijadikan dasar keputusan finansial.',
    ),
    (
      heading: '4. Penghentian & Penghapusan Akun',
      body:
          'Anda dapat berhenti menggunakan layanan atau menghapus akun secara permanen kapan saja. Penghapusan akun akan menghapus seluruh data akun di server secara permanen dan tidak dapat dibatalkan.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final sections = isPrivacyPolicy ? _privacySections : _termsSections;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: isPrivacyPolicy
            ? context.tr('Kebijakan Privasi', 'Privacy Policy')
            : context.tr('Syarat Layanan', 'Terms of Service'),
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
                color: c.surface,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isPrivacyPolicy
                        ? context.tr(
                            'Kebijakan Privasi Zetrax',
                            'Zetrax Privacy Policy',
                          )
                        : context.tr(
                            'Syarat & Ketentuan Layanan Zetrax',
                            'Zetrax Terms of Service',
                          ),
                    style: AppTypography.title3.copyWith(color: c.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    context.tr(
                      'Pembaruan terakhir: Desember 2026',
                      'Last updated: December 2026',
                    ),
                    style: AppTypography.caption.copyWith(color: c.muted),
                  ),
                  const SizedBox(height: 18),
                  for (var i = 0; i < sections.length; i++) ...[
                    if (i > 0) const SizedBox(height: 16),
                    Text(
                      sections[i].heading,
                      style: AppTypography.subheadlineEmphasized.copyWith(
                        color: c.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      sections[i].body,
                      style: AppTypography.footnote.copyWith(
                        color: c.muted,
                        height: 1.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Layar Tentang Zetrax.
class AboutZetraxScreen extends ConsumerWidget {
  const AboutZetraxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Tentang Zetrax', 'About Zetrax'),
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
            child: Column(
              children: [
                const SizedBox(height: 12),
                const ZetraxBrandLogo(size: 96, showSurfaceBadge: true),
                const SizedBox(height: 16),
                Text(
                  'Zetrax',
                  style: AppTypography.title1.copyWith(color: c.ink),
                ),
                const SizedBox(height: 4),
                Text(
                  context.tr('Versi 1.0.0 (Build 1)', 'Version 1.0.0 (Build 1)'),
                  style: AppTypography.footnote.copyWith(color: c.muted),
                ),
                const SizedBox(height: 8),
                Text(
                  context.tr(
                    'Kelola uang dengan tenang, cepat & cerdas.',
                    'Manage money calmly, quickly & smartly.',
                  ),
                  textAlign: TextAlign.center,
                  style: AppTypography.subheadline.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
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
                  _AboutInfoRow(
                    label: context.tr('Antarmuka', 'Interface'),
                    value: 'iOS 26 Native Liquid Glass',
                  ),
                  Divider(height: 1, indent: 18, endIndent: 18, color: c.divider),
                  _AboutInfoRow(
                    label: context.tr('Penyimpanan', 'Storage'),
                    value: 'Offline-First SQLite + Cloud RLS',
                  ),
                  Divider(height: 1, indent: 18, endIndent: 18, color: c.divider),
                  _AboutInfoRow(
                    label: context.tr('Mesin AI', 'AI Engine'),
                    value: 'Gemini Rolling Engine',
                  ),
                  Divider(height: 1, indent: 18, endIndent: 18, color: c.divider),
                  InteractiveTapScale(
                    pressedScale: 0.985,
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      try {
                        final models = await ref
                            .read(zetraxAiServiceProvider)
                            .fetchModelPoolStatus();
                        if (!context.mounted) return;
                        final summary = models.isEmpty
                            ? 'Rolling Gemini Pool aktif dan siap.'
                            : models
                                .map(
                                  (m) =>
                                      '${m.isNext ? '▶ ' : '• '}${m.displayName} (${m.inCooldown ? 'Cooldown' : 'Siap'})',
                                )
                                .join('\n');
                        AdaptiveAlertDialog.show(
                          context: context,
                          title: 'Status Layanan AI',
                          message: summary,
                          actions: [
                            AlertAction(
                              title: 'Tutup',
                              style: AlertActionStyle.primary,
                              onPressed: () {},
                            ),
                          ],
                        );
                      } catch (_) {
                        if (!context.mounted) return;
                        ZetraxToast.show(
                          context,
                          message: 'Tidak dapat terhubung ke server AI saat ini.',
                          type: ZetraxToastType.info,
                        );
                      }
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 15,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              context.tr(
                                'Periksa Status Layanan AI',
                                'Check AI Service Status',
                              ),
                              style: AppTypography.body.copyWith(
                                color: c.brand,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            CupertinoIcons.chevron_right,
                            size: 16,
                            color: c.muted,
                          ),
                        ],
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

class _AboutInfoRow extends StatelessWidget {
  const _AboutInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Text(label, style: AppTypography.body.copyWith(color: c.muted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: AppTypography.subheadlineEmphasized.copyWith(color: c.ink),
            ),
          ),
        ],
      ),
    );
  }
}
