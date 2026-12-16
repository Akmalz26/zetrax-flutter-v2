import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/remote/login_audit_service.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../shared/widgets/zetrax_toast.dart';

/// Halaman Audit Trail Perangkat Login:
/// Menampilkan riwayat perangkat yang pernah masuk ke akun Zetrax beserta
/// tombol untuk mengakhiri sesi di perangkat lain.
class LoginAuditTrailScreen extends ConsumerStatefulWidget {
  const LoginAuditTrailScreen({super.key});

  @override
  ConsumerState<LoginAuditTrailScreen> createState() =>
      _LoginAuditTrailScreenState();
}

class _LoginAuditTrailScreenState extends ConsumerState<LoginAuditTrailScreen> {
  List<LoginAuditEntry> _entries = const [];
  bool _loading = true;
  bool _revokingOthers = false;

  @override
  void initState() {
    super.initState();
    _loadAuditTrail();
  }

  Future<void> _loadAuditTrail() async {
    setState(() => _loading = true);
    final entries = await ref.read(loginAuditServiceProvider).fetchAuditTrail();
    if (mounted) {
      setState(() {
        _entries = entries;
        _loading = false;
      });
    }
  }

  Future<void> _revokeOtherSessions() async {
    AdaptiveAlertDialog.show(
      context: context,
      title: 'Keluar dari Perangkat Lain?',
      message:
          'Semua sesi login di perangkat lain akan segera diakhiri. Perangkat ini tetap terhubung.',
      actions: [
        AlertAction(
          title: 'Batal',
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: 'Keluar Lainnya',
          style: AlertActionStyle.destructive,
          onPressed: () async {
            setState(() => _revokingOthers = true);
            try {
              await ref.read(loginAuditServiceProvider).signOutOtherDevices();
              HapticFeedback.mediumImpact();
              if (mounted) {
                ZetraxToast.show(
                  context,
                  message: 'Seluruh sesi di perangkat lain telah diakhiri.',
                  type: ZetraxToastType.success,
                );
              }
            } catch (e) {
              if (mounted) {
                ZetraxToast.show(
                  context,
                  message: 'Gagal mengakhiri sesi lain: $e',
                  type: ZetraxToastType.error,
                );
              }
            } finally {
              if (mounted) setState(() => _revokingOthers = false);
            }
          },
        ),
      ],
    );
  }

  IconData _platformIcon(String platform) {
    final p = platform.toLowerCase();
    if (p.contains('ios')) return CupertinoIcons.device_phone_portrait;
    if (p.contains('mac')) return CupertinoIcons.device_laptop;
    if (p.contains('web')) return CupertinoIcons.globe;
    return Icons.smartphone_outlined;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Audit Trail Login', 'Login Audit Trail'),
        useNativeToolbar: true,
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'arrow.clockwise',
            icon: Icons.refresh_rounded,
            label: context.tr('Muat Ulang', 'Refresh'),
            onPressed: _loadAuditTrail,
          ),
        ],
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
                      CupertinoIcons.shield_lefthalf_fill,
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
                            'Riwayat Keamanan Perangkat',
                            'Device Security History',
                          ),
                          style: AppTypography.bodyEmphasized.copyWith(
                            color: c.ink,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          context.tr(
                            'Pantau setiap perangkat yang pernah masuk ke akun Zetrax Anda.',
                            'Monitor every device that has signed in to your Zetrax account.',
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
          const SizedBox(height: 20),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(child: CupertinoActivityIndicator(radius: 12)),
            )
          else ...[
            Padding(
              padding: const EdgeInsets.only(left: 6, bottom: 8),
              child: Text(
                '${context.tr('RIWAYAT PERANGKAT', 'DEVICE HISTORY')} (${_entries.length})',
                style: AppTypography.eyebrow.copyWith(color: c.muted),
              ),
            ),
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
                    for (var i = 0; i < _entries.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          indent: 62,
                          endIndent: 18,
                          color: c.divider,
                        ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: _entries[i].isCurrentDevice
                                    ? c.brandSoft
                                    : c.surfaceSecondary,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _platformIcon(_entries[i].platform),
                                size: 20,
                                color: _entries[i].isCurrentDevice
                                    ? c.brand
                                    : c.ink,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _entries[i].deviceName,
                                          style: AppTypography.bodyEmphasized
                                              .copyWith(color: c.ink),
                                        ),
                                      ),
                                      if (_entries[i].isCurrentDevice && i == 0)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: c.brandSoft,
                                            borderRadius: AppSpacing.brPill,
                                          ),
                                          child: Text(
                                            context.tr(
                                              'Perangkat ini',
                                              'This device',
                                            ),
                                            style: AppTypography.caption
                                                .copyWith(
                                              color: c.brand,
                                              fontWeight: FontWeight.w700,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    [
                                      _entries[i].platform,
                                      if (_entries[i].osVersion.isNotEmpty)
                                        _entries[i].osVersion,
                                      _entries[i].loginMethod,
                                    ].join(' • '),
                                    style: AppTypography.caption.copyWith(
                                      color: c.muted,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    DateFormatter.formatDetailDateTime(
                                      _entries[i].loggedInAt,
                                    ),
                                    style: AppTypography.caption.tabular
                                        .copyWith(color: c.muted),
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
            ),
            const SizedBox(height: 20),
            StaggeredEntrance(
              index: 2,
              child: SizedBox(
                height: 50,
                child: AdaptiveButton(
                  onPressed: _revokingOthers ? null : _revokeOtherSessions,
                  label: _revokingOthers
                      ? context.tr(
                          'Mengakhiri sesi lain...',
                          'Signing out other sessions...',
                        )
                      : context.tr(
                          'Keluar dari Semua Perangkat Lain',
                          'Sign Out All Other Devices',
                        ),
                  color: c.expense,
                  textColor: Colors.white,
                  borderRadius: BorderRadius.circular(25),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
