import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/biometric_auth_service.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../core/utils/guest_guard.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../../shared/widgets/modal_sheet_helper.dart';
import 'pin_lock_sheet.dart';
import '../../../shared/widgets/zetrax_toast.dart';
import '../../../../shared/widgets/zetrax_switch.dart';

/// Halaman Pengaturan Zetrax bergaya iOS 26 yang bersih, terstruktur & fungsional penuh:
/// - Header Profil lingkaran di tengah tanpa kartu (ketuk -> Edit Profil / Login)
/// - 6 Grup Menu: Umum, Tampilan, Notifikasi, Keamanan, Ekspor Data, Tentang Zetrax
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  String? _savedPin;
  String? _localAvatarFile;
  BiometricCapability _biometricCap = BiometricCapability.unavailable;
  bool _biometricEnabled = false;

  @override
  void initState() {
    super.initState();
    // Defer platform-channel work (biometrics, prefs) until the push transition ends.
    Future<void>.delayed(const Duration(milliseconds: 380), () {
      if (mounted) _loadLocalMeta();
    });
  }

  Future<void> _loadLocalMeta() async {
    try {
      final pin = await AppPinHelper.getSavedPin();
      final prefs = await SharedPreferences.getInstance();
      final avatar = prefs.getString('zetrax_avatar_path');
      final bioService = ref.read(biometricAuthServiceProvider);
      final cap = await bioService.checkCapability();
      final bioOn = await bioService.isEnabled();
      if (mounted) {
        setState(() {
          _savedPin = pin;
          _localAvatarFile = avatar;
          _biometricCap = cap;
          _biometricEnabled = bioOn && cap.isSupported;
        });
      }
    } catch (_) {}
  }

  Future<void> _openProfileAndRefresh() async {
    if (!requireLoginForFeature(context, ref, featureName: 'Edit Profil')) {
      return;
    }
    await context.push('/profile');
    await _loadLocalMeta();
  }

  // ── 1. UMUM: Bahasa & Mata Uang ───────────────────────────────────────────

  Future<void> _showLanguagePicker(String currentLocale) async {
    HapticFeedback.selectionClick();
    await showZetraxModalSheet<void>(
      context: context,
      ref: ref,
      builder: (sheetCtx) {
        final c = sheetCtx.colors;
        final bottomSafe = MediaQuery.paddingOf(sheetCtx).bottom;
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppSpacing.brSheet,
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, bottomSafe + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetGrabber(color: c.softAccent),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr('Pilih Bahasa', 'Choose Language'),
                style: AppTypography.title2.copyWith(color: c.ink),
              ),
              const SizedBox(height: 6),
              Text(
                sheetCtx.tr(
                  'Mengubah bahasa antarmuka & format tanggal di seluruh aplikasi.',
                  'Changes the interface language & date format across the entire app.',
                ),
                style: AppTypography.footnote.copyWith(color: c.muted),
              ),
              const SizedBox(height: 16),
              for (final item in const [
                ('id', 'Bahasa Indonesia', 'Indonesia (ID)'),
                ('en', 'English', 'United States (EN)'),
              ])
                _PickerOptionRow(
                  title: item.$2,
                  subtitle: item.$3,
                  selected: currentLocale == item.$1,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    DateFormatter.setActiveLocale(item.$1);
                    await ref
                        .read(financeRepositoryProvider)
                        .updateUserPreferences(localeCode: item.$1);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                    if (mounted) {
                      ZetraxToast.show(
                        context,
                        message: item.$1 == 'en'
                            ? 'Language switched to English'
                            : 'Bahasa diubah ke Bahasa Indonesia',
                        type: ZetraxToastType.success,
                      );
                    }
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _showCurrencyPicker(String currentCode) async {
    HapticFeedback.selectionClick();
    await showZetraxModalSheet<void>(
      context: context,
      ref: ref,
      builder: (sheetCtx) {
        final c = sheetCtx.colors;
        final bottomSafe = MediaQuery.paddingOf(sheetCtx).bottom;
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(sheetCtx).height * 0.72,
          ),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppSpacing.brSheet,
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, bottomSafe + 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetGrabber(color: c.softAccent),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr('Pilih Mata Uang', 'Choose Currency'),
                style: AppTypography.title2.copyWith(color: c.ink),
              ),
              const SizedBox(height: 6),
              Text(
                sheetCtx.tr(
                  'Simbol mata uang diterapkan secara langsung ke saldo, transaksi, dan laporan.',
                  'Currency symbol and rates apply immediately to balances, transactions, and reports.',
                ),
                style: AppTypography.footnote.copyWith(color: c.muted),
              ),
              const SizedBox(height: 14),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final curr in CurrencyFormatter.supportedCurrencies)
                      Builder(
                        builder: (_) {
                          final snap = ref.read(exchangeRatesProvider);
                          final rate = curr.code == 'IDR'
                              ? 1.0
                              : snap.rateBetween(from: 'IDR', to: curr.code);
                          return _PickerOptionRow(
                            leadingBadge: curr.symbol.trim(),
                            title: '${curr.code} — ${curr.name}',
                            subtitle:
                                'Contoh Rp 1.000.000 = ${CurrencyFormatter.formatRupiah(1000000, currencyCode: curr.code, rateOverride: rate)}',
                            selected: currentCode == curr.code,
                            onTap: () async {
                              HapticFeedback.selectionClick();
                              CurrencyFormatter.setActiveCurrency(
                                curr.code,
                                rateFromIdr: rate,
                              );
                              await ref
                                  .read(financeRepositoryProvider)
                                  .updateUserPreferences(
                                    primaryCurrency: curr.code,
                                  );
                              if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                              if (mounted) {
                                ZetraxToast.show(
                                  context,
                                  message: context.tr(
                                    'Mata uang diubah ke ${curr.code} (kurs Frankfurter ECB)',
                                    'Currency switched to ${curr.code} (Frankfurter ECB rate)',
                                  ),
                                  type: ZetraxToastType.success,
                                );
                              }
                            },
                          );
                        },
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

  // ── 2. TAMPILAN: Tema Aplikasi (Light / Dark / Sistem) ────────────────────

  Future<void> _showThemeModePicker(String currentMode) async {
    HapticFeedback.selectionClick();
    await showZetraxModalSheet<void>(
      context: context,
      ref: ref,
      builder: (sheetCtx) {
        final c = sheetCtx.colors;
        final bottomSafe = MediaQuery.paddingOf(sheetCtx).bottom;
        return Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: AppSpacing.brSheet,
          ),
          padding: EdgeInsets.fromLTRB(20, 14, 20, bottomSafe + 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetGrabber(color: c.softAccent),
              const SizedBox(height: 16),
              Text(
                sheetCtx.tr('Tema Aplikasi', 'App Theme'),
                style: AppTypography.title2.copyWith(color: c.ink),
              ),
              const SizedBox(height: 6),
              Text(
                sheetCtx.tr(
                  'Pilih tampilan terang, gelap, atau mengikuti pengaturan sistem perangkat.',
                  'Choose light, dark, or follow your device system appearance.',
                ),
                style: AppTypography.footnote.copyWith(color: c.muted),
              ),
              const SizedBox(height: 16),
              for (final entry in [
                (
                  'system',
                  sheetCtx.tr('Sistem', 'System'),
                  sheetCtx.tr(
                    'Otomatis ikuti pengaturan iOS/Android',
                    'Automatically follow device settings',
                  ),
                  CupertinoIcons.device_phone_portrait,
                ),
                (
                  'light',
                  sheetCtx.tr('Terang (Light)', 'Light'),
                  sheetCtx.tr(
                    'Tampilan cerah & jernih sepanjang hari',
                    'Bright and crisp look all day',
                  ),
                  CupertinoIcons.sun_max,
                ),
                (
                  'dark',
                  sheetCtx.tr('Gelap (Dark)', 'Dark'),
                  sheetCtx.tr(
                    'Nyaman di mata saat kondisi minim cahaya',
                    'Comfortable on the eyes in low light',
                  ),
                  CupertinoIcons.moon,
                ),
              ])
                _PickerOptionRow(
                  icon: entry.$4,
                  title: entry.$2,
                  subtitle: entry.$3,
                  selected: currentMode == entry.$1,
                  onTap: () async {
                    HapticFeedback.selectionClick();
                    await ref
                        .read(financeRepositoryProvider)
                        .updateUserPreferences(themeMode: entry.$1);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  // ── 4. KEAMANAN: PIN Aplikasi & Biometrik ─────────────────────────────────

  Future<void> _showPinOptionsSheet() async {
    if (!requireLoginForFeature(context, ref, featureName: 'PIN Aplikasi')) {
      return;
    }
    if (_savedPin == null) {
      await _setupPin();
      return;
    }

    await showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('PIN Aplikasi (Aktif)'),
        message: const Text('Kelola kunci PIN 4 digit aplikasi Zetrax'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _testPinUnlock();
            },
            child: const Text('Uji Layar Kunci PIN'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Navigator.of(ctx).pop();
              _setupPin();
            },
            child: const Text('Ubah PIN 4 Digit'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.of(ctx).pop();
              await AppPinHelper.savePin(null);
              if (!mounted) return;
              setState(() => _savedPin = null);
              ZetraxToast.show(
                context,
                message: 'PIN aplikasi berhasil dinonaktifkan.',
                type: ZetraxToastType.info,
              );
            },
            child: const Text('Nonaktifkan PIN'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Batal'),
        ),
      ),
    );
  }

  Future<void> _setupPin() async {
    final createdPin = await showZetraxModalSheet<String>(
      context: context,
      ref: ref,
      builder: (_) => const PinPadSheet(isSetupMode: true),
    );
    if (createdPin != null && createdPin.length == 4 && mounted) {
      await AppPinHelper.savePin(createdPin);
      setState(() => _savedPin = createdPin);
      if (mounted) {
        ZetraxToast.show(
          context,
          message: 'PIN aplikasi 4 digit berhasil diaktifkan!',
          type: ZetraxToastType.success,
        );
      }
    }
  }

  Future<void> _testPinUnlock() async {
    if (_savedPin == null) return;
    final bioService = ref.read(biometricAuthServiceProvider);
    final res = await showZetraxModalSheet<String>(
      context: context,
      ref: ref,
      isDismissible: false,
      builder: (_) => PinPadSheet(
        isSetupMode: false,
        expectedPin: _savedPin,
        biometricLabel: _biometricCap.label,
        onBiometricUnlock: _biometricEnabled
            ? () => bioService.authenticate(
                  reason: 'Buka kunci Zetrax dengan ${_biometricCap.label}',
                )
            : null,
      ),
    );
    if (res == 'verified' && mounted) {
      ZetraxToast.show(
        context,
        message: 'PIN terverifikasi!',
        type: ZetraxToastType.success,
      );
    }
  }

  Future<void> _toggleBiometric(bool enable) async {
    if (!requireLoginForFeature(
      context,
      ref,
      featureName: 'Kunci Biometrik',
    )) {
      return;
    }
    final bioService = ref.read(biometricAuthServiceProvider);
    if (!enable) {
      await bioService.setEnabled(false);
      if (mounted) {
        setState(() => _biometricEnabled = false);
        ZetraxToast.show(
          context,
          message: 'Kunci biometrik dinonaktifkan.',
          type: ZetraxToastType.info,
        );
      }
      return;
    }

    if (!_biometricCap.isSupported) {
      ZetraxToast.show(
        context,
        message: 'Perangkat ini tidak mendukung Face ID atau Sidik Jari.',
        type: ZetraxToastType.warning,
      );
      return;
    }

    final authenticated = await bioService.authenticate(
      reason: 'Aktifkan ${_biometricCap.label} untuk mengunci aplikasi Zetrax',
    );
    if (!mounted) return;
    if (authenticated) {
      await bioService.setEnabled(true);
      if (!mounted) return;
      setState(() => _biometricEnabled = true);
      HapticFeedback.mediumImpact();
      ZetraxToast.show(
        context,
        message: '${_biometricCap.label} berhasil diaktifkan!',
        type: ZetraxToastType.success,
      );
    } else {
      ZetraxToast.show(
        context,
        message: 'Verifikasi ${_biometricCap.label} dibatalkan atau gagal.',
        type: ZetraxToastType.error,
      );
    }
  }

  // ── 5. EKSPOR DATA: Hapus Semua Data & Hapus Akun ─────────────────────────

  Future<void> _confirmClearAllData() async {
    final isGuest = ref.read(isGuestModeProvider);
    AdaptiveAlertDialog.show(
      context: context,
      title: 'Hapus Semua Data?',
      message:
          'Seluruh dompet, transaksi, anggaran, target tabungan, cicilan, dan notifikasi lokal akan dihapus secara permanen.',
      actions: [
        AlertAction(
          title: 'Batal',
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: 'Hapus Semua',
          style: AlertActionStyle.destructive,
          onPressed: () async {
            if (isGuest) {
              await ref.read(financeRepositoryProvider).clearAllForGuest();
            } else {
              await ref.read(financeRepositoryProvider).clearAllForGuest();
              ref.read(supabaseSyncServiceProvider).scheduleBackgroundPush();
            }
            HapticFeedback.heavyImpact();
            if (mounted) {
              ZetraxToast.show(
                context,
                message: 'Seluruh data aplikasi berhasil dihapus.',
                type: ZetraxToastType.info,
              );
            }
          },
        ),
      ],
    );
  }

  Future<void> _confirmDeleteAccount() async {
    if (!requireLoginForFeature(context, ref, featureName: 'Hapus Akun')) {
      return;
    }
    AdaptiveAlertDialog.show(
      context: context,
      title: 'Hapus Akun Permanen?',
      message:
          'Seluruh akun cloud Supabase beserta data transaksi, dompet, anggaran, riwayat login, dan riwayat AI Anda akan dihapus secara permanen dan tidak dapat dipulihkan.',
      actions: [
        AlertAction(
          title: 'Batal',
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: 'Hapus Akun',
          style: AlertActionStyle.destructive,
          onPressed: () async {
            try {
              await ref
                  .read(supabaseSyncServiceProvider)
                  .deleteMyCloudAccount();
              await ref.read(financeRepositoryProvider).clearAllForGuest();
              ref.invalidate(authSessionProvider);
              if (mounted) {
                ZetraxToast.show(
                  context,
                  message: 'Akun cloud berhasil dihapus secara permanen.',
                  type: ZetraxToastType.info,
                );
                context.go('/login');
              }
            } catch (e) {
              if (mounted) {
                ZetraxToast.show(
                  context,
                  message: e.toString().replaceFirst('Exception: ', ''),
                  type: ZetraxToastType.error,
                );
              }
            }
          },
        ),
      ],
    );
  }

  String _themeModeLabel(BuildContext context, String mode) => switch (mode) {
        'light' => context.tr('Terang', 'Light'),
        'dark' => context.tr('Gelap', 'Dark'),
        _ => context.tr('Sistem', 'System'),
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final isGuest = ref.watch(isGuestModeProvider);
    final pref = ref.watch(userPreferencesProvider).asData?.value;
    final activePalette = ref.watch(activeColorPaletteProvider);

    final fullName = isGuest
        ? context.tr('Mode Guest', 'Guest Mode')
        : (pref?.displayName ?? 'Al');
    final subtitleLabel = isGuest
        ? context.tr(
            'Ketuk untuk masuk atau daftar akun',
            'Tap to sign in or create an account',
          )
        : '@${pref?.username ?? 'al_zetrax'}';
    final initials = isGuest
        ? 'G'
        : (fullName.trim().isNotEmpty
            ? fullName.trim().substring(0, 1).toUpperCase()
            : 'Z');
    final hasValidAvatar = !isGuest &&
        _localAvatarFile != null &&
        File(_localAvatarFile!).existsSync();

    final localeCode = pref?.localeCode ?? 'id';
    final currencyCode = pref?.primaryCurrency ?? 'IDR';
    final currencyInfo = CurrencyFormatter.byCode(currencyCode);
    final themeModeStr = pref?.themeMode ?? 'system';
    final hideByDefault = pref?.hideBalanceByDefault ?? false;
    final activeSwatchColor =
        isDark ? activePalette.darkBrand : activePalette.lightBrand;

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Pengaturan', 'Settings'),
        useNativeToolbar: true,
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'pencil',
            icon: Icons.edit_outlined,
            label: context.tr('Edit Profil', 'Edit Profile'),
            onPressed: _openProfileAndRefresh,
          ),
        ],
      ),
      body: ListView(
        physics: PlatformInfo.isIOS
            ? const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              )
            : const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, topPad, 16, 48),
        children: [
          // 0. CENTERED CIRCLE PROFILE HEADER (NO CARD — Tap opens Edit Profil / Login)
          StaggeredEntrance(
            index: 0,
            child: Center(
              child: InteractiveTapScale(
                onTap: () {
                  if (isGuest) {
                    context.push('/login');
                  } else {
                    _openProfileAndRefresh();
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 280),
                        width: 90,
                        height: 90,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: c.brand, // Pure solid color
                          shape: BoxShape.circle,
                          image: hasValidAvatar
                              ? DecorationImage(
                                  image: FileImage(File(_localAvatarFile!)),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: hasValidAvatar
                            ? null
                            : Text(
                                initials,
                                style: AppTypography.largeTitle.copyWith(
                                  color: Colors.white,
                                ),
                              ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        fullName,
                        textAlign: TextAlign.center,
                        style: AppTypography.title2.copyWith(color: c.ink),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitleLabel,
                        textAlign: TextAlign.center,
                        style: AppTypography.footnote.copyWith(
                          color: isGuest ? c.brand : c.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // 1. UMUM (Bahasa, Mata uang, Konversi mata uang)
          StaggeredEntrance(
            index: 1,
            child: _SettingsSection(
              title: context.tr('Umum', 'General'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.globe,
                  title: context.tr('Bahasa', 'Language'),
                  valueText: localeCode == 'en' ? 'English' : 'Indonesia',
                  onTap: () => _showLanguagePicker(localeCode),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.money_dollar_circle,
                  title: context.tr('Mata uang', 'Currency'),
                  valueText:
                      '${currencyInfo.code} (${currencyInfo.symbol.trim()})',
                  onTap: () => _showCurrencyPicker(currencyCode),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.arrow_2_circlepath,
                  title: context.tr('Konversi mata uang', 'Currency converter'),
                  subtitle: context.tr(
                    'Kurs real-time Frankfurter (ECB)',
                    'Real-time Frankfurter (ECB) rates',
                  ),
                  showDivider: false,
                  onTap: () => context.push('/currency-converter'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 2. TAMPILAN (Tema aplikasi, Tema warna 16 solid)
          StaggeredEntrance(
            index: 2,
            child: _SettingsSection(
              title: context.tr('Tampilan', 'Appearance'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.circle_lefthalf_fill,
                  title: context.tr('Tema aplikasi', 'App theme'),
                  valueText: _themeModeLabel(context, themeModeStr),
                  onTap: () => _showThemeModePicker(themeModeStr),
                ),
                _LineMenuRow(
                  icon: Icons.palette_outlined,
                  title: context.tr('Tema warna', 'Color theme'),
                  showDivider: false,
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 14,
                        height: 14,
                        decoration: BoxDecoration(
                          color: activeSwatchColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        activePalette.name,
                        style: AppTypography.footnote.copyWith(color: c.muted),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        CupertinoIcons.chevron_right,
                        size: 16,
                        color: c.muted,
                      ),
                    ],
                  ),
                  onTap: () => context.push('/settings/appearance'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 3. NOTIFIKASI
          StaggeredEntrance(
            index: 3,
            child: _SettingsSection(
              title: context.tr('Notifikasi', 'Notifications'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.bell,
                  title: context.tr(
                    'Pengaturan notifikasi',
                    'Notification settings',
                  ),
                  subtitle: context.tr(
                    'Cicilan jatuh tempo, batas anggaran & pengingat',
                    'Installment due dates, budget limits & reminders',
                  ),
                  showDivider: false,
                  onTap: () => context.push('/settings/notifications'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 4. KEAMANAN (PIN, Biometrik, Samarkan saldo default, Audit trail)
          StaggeredEntrance(
            index: 4,
            child: _SettingsSection(
              title: context.tr('Keamanan', 'Security'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.lock,
                  title: context.tr('PIN aplikasi', 'App PIN'),
                  valueText: _savedPin != null
                      ? context.tr('Aktif', 'On')
                      : context.tr('Nonaktif', 'Off'),
                  onTap: _showPinOptionsSheet,
                ),
                if (_biometricCap.isSupported)
                  _LineMenuRow(
                    icon: _biometricCap.hasFaceId
                        ? CupertinoIcons.viewfinder
                        : Icons.fingerprint_rounded,
                    title: context.tr(
                      'Kunci dengan biometrik',
                      'Biometric lock',
                    ),
                    subtitle: _biometricCap.label,
                    trailing: ZetraxSwitch(
                      value: _biometricEnabled,
                      onChanged: _toggleBiometric,
                    ),
                  ),
                _LineMenuRow(
                  icon: CupertinoIcons.eye_slash,
                  title: context.tr(
                    'Samarkan saldo default',
                    'Hide balance by default',
                  ),
                  trailing: ZetraxSwitch(
                    value: hideByDefault,
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      ref
                          .read(financeRepositoryProvider)
                          .updateUserPreferences(hideBalanceByDefault: v);
                      ref.invalidate(balanceMaskOverrideProvider);
                    },
                  ),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.device_laptop,
                  title: context.tr(
                    'Audit trail perangkat login',
                    'Login device audit trail',
                  ),
                  subtitle: context.tr(
                    'Lihat perangkat yang pernah masuk ke akun',
                    'View devices that have signed in to your account',
                  ),
                  showDivider: false,
                  onTap: () {
                    if (!requireLoginForFeature(
                      context,
                      ref,
                      featureName: context.tr(
                        'Audit Trail Login',
                        'Login Audit Trail',
                      ),
                    )) {
                      return;
                    }
                    context.push('/settings/audit-trail');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 5. EKSPOR DATA (Ekspor & Impor, Hapus semua data, Hapus akun)
          StaggeredEntrance(
            index: 5,
            child: _SettingsSection(
              title: context.tr('Ekspor Data', 'Data Export'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.arrow_up_arrow_down,
                  title: context.tr(
                    'Ekspor & impor data aplikasi',
                    'Export & import app data',
                  ),
                  subtitle: context.tr(
                    'Cadangan JSON, pemulihan & laporan PDF/CSV',
                    'JSON backup, restore & PDF/CSV reports',
                  ),
                  onTap: () {
                    if (!requireLoginForFeature(
                      context,
                      ref,
                      featureName: context.tr(
                        'Ekspor & Impor Data',
                        'Export & Import Data',
                      ),
                    )) {
                      return;
                    }
                    context.push('/settings/data-transfer');
                  },
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.trash,
                  title: context.tr('Hapus semua data', 'Clear all data'),
                  isDestructive: true,
                  onTap: _confirmClearAllData,
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.person_crop_circle_badge_xmark,
                  title: context.tr('Hapus akun', 'Delete account'),
                  isDestructive: true,
                  showDivider: false,
                  onTap: _confirmDeleteAccount,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // 6. TENTANG ZETRAX (Bantuan, Kebijakan Privasi, Syarat Layanan, Tentang)
          StaggeredEntrance(
            index: 6,
            child: _SettingsSection(
              title: context.tr('Tentang Zetrax', 'About Zetrax'),
              children: [
                _LineMenuRow(
                  icon: CupertinoIcons.question_circle,
                  title: context.tr('Bantuan', 'Help'),
                  onTap: () => context.push('/settings/help'),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.hand_raised,
                  title: context.tr('Kebijakan Privasi', 'Privacy Policy'),
                  onTap: () => context.push('/settings/privacy'),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.doc_plaintext,
                  title: context.tr('Syarat Layanan', 'Terms of Service'),
                  onTap: () => context.push('/settings/terms'),
                ),
                _LineMenuRow(
                  icon: CupertinoIcons.info_circle,
                  title: context.tr('Tentang', 'About'),
                  valueText: 'v1.0.0',
                  showDivider: false,
                  onTap: () => context.push('/settings/about'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.children,
  });

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 10, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: AppTypography.eyebrow.copyWith(
              color: c.muted,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 280),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(children: children),
        ),
      ],
    );
  }
}

class _LineMenuRow extends StatelessWidget {
  const _LineMenuRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.valueText,
    this.trailing,
    this.isDestructive = false,
    this.showDivider = true,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? valueText;
  final Widget? trailing;
  final bool isDestructive;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fgColor = isDestructive ? c.expense : c.ink;

    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: Row(
        children: [
          Icon(icon, size: 22, color: fgColor),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTypography.body.copyWith(
                    color: fgColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(color: c.muted),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null)
            trailing!
          else ...[
            if (valueText != null) ...[
              const SizedBox(width: 8),
              Text(
                valueText!,
                style: AppTypography.footnote.copyWith(color: c.muted),
              ),
            ],
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_right,
              size: 16,
              color: isDestructive
                  ? c.expense.withValues(alpha: 0.7)
                  : c.muted,
            ),
          ],
        ],
      ),
    );

    return Column(
      children: [
        if (onTap != null)
          InteractiveTapScale(
            pressedScale: 0.985,
            onTap: onTap,
            child: content,
          )
        else
          content,
        if (showDivider)
          Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
      ],
    );
  }
}

class _SheetGrabber extends StatelessWidget {
  const _SheetGrabber({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 38,
        height: 5,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

class _PickerOptionRow extends StatelessWidget {
  const _PickerOptionRow({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
    this.icon,
    this.leadingBadge,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? leadingBadge;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InteractiveTapScale(
      pressedScale: 0.985,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? c.brandSoft : c.surfaceSecondary,
          borderRadius: AppSpacing.brCompact,
          border: Border.all(
            color: selected ? c.brand : Colors.transparent,
            width: 1.4,
          ),
        ),
        child: Row(
          children: [
            if (leadingBadge != null) ...[
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? c.brand : c.surface,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  leadingBadge!,
                  style: AppTypography.subheadlineEmphasized.copyWith(
                    color: selected ? Colors.white : c.ink,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ] else if (icon != null) ...[
              Icon(icon, size: 22, color: selected ? c.brand : c.ink),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.bodyEmphasized.copyWith(
                      color: selected ? c.brand : c.ink,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: AppTypography.caption.copyWith(color: c.muted),
                  ),
                ],
              ),
            ),
            if (selected)
              Icon(
                CupertinoIcons.checkmark_alt,
                size: 19,
                color: c.brand,
              ),
          ],
        ),
      ),
    );
  }
}
