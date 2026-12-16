import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/guest_guard.dart';
import '../../../../data/local/app_database.dart';
import '../../../../shared/providers/app_providers.dart';
import '../../../../shared/widgets/interactive_motion.dart';
import '../../../shared/widgets/zetrax_toast.dart';
import '../../../../shared/widgets/zetrax_switch.dart';

/// Halaman Pengaturan Notifikasi Zetrax:
/// Cicilan jatuh tempo, batas anggaran, target tabungan, pengingat harian,
/// ringkasan mingguan, dan peringatan keamanan login.
class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key});

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    HapticFeedback.mediumImpact();
    final db = ref.read(zetraxDatabaseProvider);
    await db.into(db.appNotifications).insert(
          AppNotificationsCompanion.insert(
            id: const Uuid().v4(),
            title: context.tr(
              'Uji Pengingat Zetrax Aktif',
              'Zetrax Test Reminder Active',
            ),
            body: context.tr(
              'Pengaturan notifikasi cicilan, anggaran, dan keamanan Anda berjalan dengan normal.',
              'Your installment, budget, and security notification settings are working properly.',
            ),
            type: const Value('system'),
          ),
        );
    if (context.mounted) {
      ZetraxToast.show(
        context,
        message: context.tr(
          'Notifikasi uji berhasil dikirim ke Kotak Masuk.',
          'Test notification sent to Inbox.',
        ),
        type: ZetraxToastType.success,
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final state = ref.watch(notificationSettingsProvider);
    final notifier = ref.read(notificationSettingsProvider.notifier);
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).asData?.value ?? 0;

    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Pengaturan Notifikasi', 'Notification Settings'),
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
            child: _SectionBox(
              title: context.tr('PENGINGAT KEUANGAN', 'FINANCIAL REMINDERS'),
              children: [
                _NotifToggleRow(
                  icon: CupertinoIcons.calendar_badge_minus,
                  title: context.tr('Cicilan jatuh tempo', 'Installment due dates'),
                  subtitle: context.tr(
                    'Ingatkan sebelum tanggal jatuh tempo cicilan',
                    'Remind before installment due date',
                  ),
                  value: state.installmentDueReminder,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(installmentDueReminder: v));
                  },
                ),
                if (state.installmentDueReminder)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(54, 0, 18, 14),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final entry in [
                          (3, context.tr('H-3', '3d before')),
                          (1, context.tr('H-1', '1d before')),
                          (0, context.tr('Hari H', 'Due day')),
                        ])
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              notifier.update(
                                state.copyWith(
                                  installmentDaysBefore: entry.$1,
                                ),
                              );
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: state.installmentDaysBefore == entry.$1
                                    ? c.brand
                                    : c.surfaceSecondary,
                                borderRadius: AppSpacing.brChip,
                              ),
                              child: Text(
                                entry.$2,
                                style: AppTypography.caption.copyWith(
                                  color: state.installmentDaysBefore == entry.$1
                                      ? Colors.white
                                      : c.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
                _NotifToggleRow(
                  icon: CupertinoIcons.gauge,
                  title: context.tr(
                    'Batas anggaran (80% & 100%)',
                    'Budget limits (80% & 100%)',
                  ),
                  subtitle: context.tr(
                    'Peringatan saat pengeluaran mendekati batas bulanan',
                    'Alert when spending nears your monthly limit',
                  ),
                  value: state.budgetLimitAlerts,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(budgetLimitAlerts: v));
                  },
                ),
                Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
                _NotifToggleRow(
                  icon: CupertinoIcons.flag,
                  title: context.tr('Target tabungan', 'Saving goals'),
                  subtitle: context.tr(
                    'Kabar progres dan perayaan saat target tercapai',
                    'Progress updates and celebrations when goals are reached',
                  ),
                  value: state.savingGoalUpdates,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(savingGoalUpdates: v));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          StaggeredEntrance(
            index: 1,
            child: _SectionBox(
              title: context.tr('KEBIASAAN & KEAMANAN', 'HABITS & SECURITY'),
              children: [
                _NotifToggleRow(
                  icon: CupertinoIcons.clock,
                  title: context.tr(
                    'Pengingat catat harian',
                    'Daily logging reminder',
                  ),
                  subtitle: context.tr(
                    'Ingatkan mencatat transaksi setiap pukul ${state.dailyReminderHour.toString().padLeft(2, '0')}.00',
                    'Remind to log transactions every day at ${state.dailyReminderHour.toString().padLeft(2, '0')}:00',
                  ),
                  value: state.dailyRecordReminder,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(dailyRecordReminder: v));
                  },
                ),
                if (state.dailyRecordReminder)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(54, 0, 18, 14),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        for (final hour in const [19, 20, 21, 22])
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              notifier.update(
                                state.copyWith(dailyReminderHour: hour),
                              );
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: state.dailyReminderHour == hour
                                    ? c.brand
                                    : c.surfaceSecondary,
                                borderRadius: AppSpacing.brChip,
                              ),
                              child: Text(
                                '${hour.toString().padLeft(2, '0')}.00',
                                style: AppTypography.caption.copyWith(
                                  color: state.dailyReminderHour == hour
                                      ? Colors.white
                                      : c.ink,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
                _NotifToggleRow(
                  icon: CupertinoIcons.chart_bar,
                  title: context.tr(
                    'Ringkasan arus kas mingguan',
                    'Weekly cashflow digest',
                  ),
                  subtitle: context.tr(
                    'Evaluasi pemasukan & pengeluaran setiap akhir pekan',
                    'Review income & expenses every weekend',
                  ),
                  value: state.weeklySummaryDigest,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(weeklySummaryDigest: v));
                  },
                ),
                Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
                _NotifToggleRow(
                  icon: CupertinoIcons.shield,
                  title: context.tr(
                    'Peringatan login perangkat baru',
                    'New device login alerts',
                  ),
                  subtitle: context.tr(
                    'Beri tahu jika akun masuk dari perangkat lain',
                    'Notify when your account signs in on another device',
                  ),
                  value: state.securityLoginAlerts,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    notifier.update(state.copyWith(securityLoginAlerts: v));
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          StaggeredEntrance(
            index: 2,
            child: _SectionBox(
              title: context.tr('TINDAKAN', 'ACTIONS'),
              children: [
                InteractiveTapScale(
                  pressedScale: 0.985,
                  onTap: () {
                    if (!requireLoginForFeature(
                      context,
                      ref,
                      featureName: context.tr('Notifikasi', 'Notifications'),
                    )) {
                      return;
                    }
                    context.push('/notifications');
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.tray, size: 22, color: c.ink),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Buka Kotak Masuk Notifikasi',
                              'Open Notification Inbox',
                            ),
                            style: AppTypography.body.copyWith(
                              color: c.ink,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (unreadCount > 0)
                          Container(
                            margin: const EdgeInsets.only(right: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: c.brand,
                              borderRadius: AppSpacing.brPill,
                            ),
                            child: Text(
                              '$unreadCount',
                              style: AppTypography.caption.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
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
                Divider(height: 1, indent: 56, endIndent: 18, color: c.divider),
                InteractiveTapScale(
                  pressedScale: 0.985,
                  onTap: () => _sendTestNotification(context, ref),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 15,
                    ),
                    child: Row(
                      children: [
                        Icon(CupertinoIcons.bell, size: 22, color: c.brand),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text(
                            context.tr(
                              'Kirim Notifikasi Uji Coba',
                              'Send Test Notification',
                            ),
                            style: AppTypography.body.copyWith(
                              color: c.brand,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionBox extends StatelessWidget {
  const _SectionBox({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 6, bottom: 8),
          child: Text(
            title,
            style: AppTypography.eyebrow.copyWith(color: c.muted),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(24),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ],
    );
  }
}

class _NotifToggleRow extends StatelessWidget {
  const _NotifToggleRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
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
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTypography.caption.copyWith(color: c.muted),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          ZetraxSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
