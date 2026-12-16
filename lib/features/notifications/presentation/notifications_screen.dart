import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/app_l10n.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_spacing.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/providers/app_providers.dart';

/// Pusat Notifikasi (`PRD.md` §6.15).
class NotificationsScreen extends ConsumerWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.colors;
    final notifsAsync = ref.watch(notificationsProvider);
    final topSafe = MediaQuery.paddingOf(context).top;
    final topPad = PlatformInfo.isIOS26OrHigher() ? (topSafe + 56) : 16.0;

    return AdaptiveScaffold(
      backgroundColor: c.background,
      appBar: AdaptiveAppBar(
        title: context.tr('Notifikasi', 'Notifications'),
        useNativeToolbar: true,
        actions: [
          AdaptiveAppBarAction(
            iosSymbol: 'checkmark.circle',
            icon: Icons.done_all_rounded,
            label: context.tr('Tandai semua dibaca', 'Mark all read'),
            onPressed: () {
              ref.read(financeRepositoryProvider).markAllNotificationsRead();
            },
          ),
        ],
      ),
      body: notifsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator.adaptive()),
        error: (e, _) => Center(
          child: Text('${context.tr('Gagal memuat', 'Failed to load')}: $e'),
        ),
        data: (items) {
          if (items.isEmpty) {
            return Center(
              child: Text(
                context.tr(
                  'Belum ada notifikasi baru',
                  'No new notifications yet',
                ),
                style: AppTypography.body.copyWith(color: c.muted),
              ),
            );
          }

          return ListView.separated(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.screenPadding,
              topPad,
              AppSpacing.screenPadding,
              32,
            ),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final n = items[index];
              return GestureDetector(
                onTap: () {
                  ref
                      .read(financeRepositoryProvider)
                      .markNotificationRead(n.id);
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: AppSpacing.brCompact,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (!n.isRead)
                        Container(
                          margin: const EdgeInsets.only(top: 6, right: 10),
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: c.expense,
                            shape: BoxShape.circle,
                          ),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              n.title,
                              style: AppTypography.bodyEmphasized.copyWith(
                                color: c.ink,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              n.body,
                              style: AppTypography.footnote.copyWith(
                                color: c.muted,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              DateFormatter.formatDetailDateTime(n.createdAt),
                              style: AppTypography.caption.copyWith(
                                color: c.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
