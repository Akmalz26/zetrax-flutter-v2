import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/supabase_config.dart';
import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/utils/adaptive_icons.dart';
import '../../core/utils/guest_guard.dart';
import '../../features/transactions/presentation/transaction_form_sheet.dart';
import '../providers/app_providers.dart';
import 'modal_sheet_helper.dart';
import 'smart_capture_preview_sheet.dart';
import 'zetrax_fab.dart';
import 'zetrax_toast.dart';

/// Master App Shell implementing iOS 26 Liquid Glass chrome (`PRD.md` §5.3 & §6.16)
/// and responsive layout (`< 600` compact, `600–839` centered medium, `>= 840` rail).
class ZetraxShellScaffold extends ConsumerStatefulWidget {
  const ZetraxShellScaffold({
    super.key,
    required this.navigationShell,
  });

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<ZetraxShellScaffold> createState() =>
      _ZetraxShellScaffoldState();
}

class _ZetraxShellScaffoldState extends ConsumerState<ZetraxShellScaffold> {
  bool _fabVisibleByScroll = true;

  void _onTabTapped(int index) {
    HapticFeedback.selectionClick();
    setState(() => _fabVisibleByScroll = true);
    widget.navigationShell.goBranch(
      index,
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  bool _handleScrollNotification(ScrollNotification notification) {
    if (notification.depth > 1) return false;

    if (notification is ScrollUpdateNotification) {
      final pixels = notification.metrics.pixels;
      final delta = notification.scrollDelta ?? 0;
      if (pixels <= 24 && !_fabVisibleByScroll) {
        setState(() => _fabVisibleByScroll = true);
      } else if (delta > 6 && pixels > 60 && _fabVisibleByScroll) {
        setState(() => _fabVisibleByScroll = false);
      } else if (delta < -6 && !_fabVisibleByScroll) {
        setState(() => _fabVisibleByScroll = true);
      }
    }
    return false;
  }

  Future<void> _handleQuickAdd(QuickAddAction action) async {
    switch (action) {
      case QuickAddAction.manual:
        final saved = await TransactionFormSheet.show(
          context,
          ref,
          initialType: 'expense',
        );
        if (saved == true && mounted) {
          ZetraxToast.show(
            context,
            message: context.tr('Transaksi disimpan', 'Transaction saved'),
            type: ZetraxToastType.success,
          );
        }
      case QuickAddAction.transfer:
        if (!requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Transfer antar dompet', 'Wallet transfer'),
        )) {
          return;
        }
        final saved = await TransactionFormSheet.show(
          context,
          ref,
          initialType: 'transfer',
        );
        if (saved == true && mounted) {
          ZetraxToast.show(
            context,
            message: context.tr(
              'Transfer antar dompet disimpan',
              'Wallet transfer saved',
            ),
            type: ZetraxToastType.success,
          );
        }
      case QuickAddAction.voice:
      case QuickAddAction.scan:
        if (action == QuickAddAction.scan &&
            !requireLoginForFeature(
              context,
              ref,
              featureName: context.tr('Scan Struk AI', 'AI Receipt Scan'),
            )) {
          return;
        }
        final captured = await showZetraxModalSheet<SmartCaptureResult>(
          context: context,
          ref: ref,
          builder: (_) => SmartCapturePreviewSheet(
            isVoice: action == QuickAddAction.voice,
          ),
        );
        if (captured != null && mounted) {
          final saved = await TransactionFormSheet.show(
            context,
            ref,
            initialType: captured.type,
            prefill: captured,
          );
          if (saved == true && mounted) {
            ZetraxToast.show(
              context,
              message: context.tr('Transaksi disimpan', 'Transaction saved'),
              type: ZetraxToastType.success,
            );
          }
        }
    }
  }

  Future<void> _handleMoreMenuSelection(String value) async {
    switch (value) {
      case 'ai':
        if (!requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Asisten AI', 'AI Assistant'),
        )) {
          return;
        }
        context.push('/ai-assistant');
      case 'profile':
        if (!requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Edit Profil', 'Edit Profile'),
        )) {
          return;
        }
        context.push('/profile');
      case 'settings':
        context.push('/settings');
      case 'export':
        if (!requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Laporan & Export', 'Reports & Export'),
        )) {
          return;
        }
        context.push('/reports');
      case 'converter':
        if (!requireLoginForFeature(
          context,
          ref,
          featureName: context.tr('Konversi Mata Uang', 'Currency Converter'),
        )) {
          return;
        }
        context.push('/currency-converter');
      case 'theme':
        context.push('/settings/appearance');
      case 'help':
        AdaptiveAlertDialog.show(
          context: context,
          title: context.tr('Bantuan Zetrax', 'Zetrax Help'),
          message: context.tr(
            'Ketuk tombol (+) di kanan bawah untuk mencatat transaksi manual, transfer, suara AI, atau struk dalam hitungan detik.\n\nBuka Asisten AI dari menu (•••) atau kartu Insight di Beranda.',
            'Tap the (+) button at the bottom right to record manual transactions, transfers, AI voice notes, or receipts in seconds.\n\nOpen AI Assistant from the (•••) menu or the Insight card on Home.',
          ),
          icon: PlatformInfo.isIOS26OrHigher()
              ? 'questionmark.circle.fill'
              : Icons.help_outline_rounded,
          actions: [
            AlertAction(
              title: context.tr('Mengerti', 'Got it'),
              style: AlertActionStyle.primary,
              onPressed: () {},
            ),
          ],
        );
      case 'login':
        context.push('/login');
      case 'logout':
        AdaptiveAlertDialog.show(
          context: context,
          title: context.tr('Keluar dari Akun Cloud?', 'Sign Out of Cloud Account?'),
          message: context.tr(
            'Data lokal Anda tetap aman di perangkat ini, dan sinkronisasi otomatis akan dihentikan hingga Anda masuk kembali.',
            'Your local data stays safe on this device, and automatic sync will pause until you sign back in.',
          ),
          icon: PlatformInfo.isIOS26OrHigher()
              ? 'person.crop.circle.badge.exclamationmark'
              : Icons.logout_rounded,
          actions: [
            AlertAction(
              title: context.tr('Batal', 'Cancel'),
              style: AlertActionStyle.cancel,
              onPressed: () {},
            ),
            AlertAction(
              title: context.tr('Keluar', 'Sign Out'),
              style: AlertActionStyle.destructive,
              onPressed: () async {
                await SupabaseConfig.clientOrNull?.auth.signOut();
                ref.invalidate(authSessionProvider);
                if (mounted) {
                  context.go('/login');
                }
              },
            ),
          ],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isIOS26 = PlatformInfo.isIOS26OrHigher();
    final isModalOpen = ref.watch(isModalSheetOpenProvider);
    final unreadCount =
        ref.watch(unreadNotificationCountProvider).asData?.value ?? 0;
    final width = MediaQuery.sizeOf(context).width;
    final isExpanded = width >= AppSpacing.mediumMaxWidth;
    final isMedium =
        width >= AppSpacing.compactMaxWidth && width < AppSpacing.mediumMaxWidth;

    final currentTab = widget.navigationShell.currentIndex;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final session = ref.watch(authSessionProvider).asData?.value;
    final isSignedIn = session != null;

    final moreMenuItems = <AdaptivePopupMenuEntry>[
      AdaptivePopupMenuItem<String>(
        label: context.tr('Profil', 'Profile'),
        icon: isIOS26 ? 'person' : Icons.person_outline_rounded,
        value: 'profile',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Asisten AI', 'AI Assistant'),
        icon: isIOS26 ? 'sparkles' : Icons.auto_awesome_rounded,
        value: 'ai',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Konversi Mata Uang', 'Currency Converter'),
        icon: isIOS26 ? 'arrow.2.circlepath' : Icons.currency_exchange_rounded,
        value: 'converter',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Laporan & Export', 'Reports & Export'),
        icon: isIOS26 ? 'square.and.arrow.up' : Icons.ios_share_rounded,
        value: 'export',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Tema', 'Theme'),
        icon: isIOS26 ? 'moon' : Icons.dark_mode_outlined,
        value: 'theme',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Pengaturan', 'Settings'),
        icon: isIOS26 ? 'gearshape' : Icons.settings_outlined,
        value: 'settings',
      ),
      AdaptivePopupMenuItem<String>(
        label: context.tr('Bantuan', 'Help'),
        icon: isIOS26 ? 'questionmark.circle' : Icons.help_outline_rounded,
        value: 'help',
      ),
      const AdaptivePopupMenuDivider(),
      if (isSignedIn)
        AdaptivePopupMenuItem<String>(
          label: context.tr('Keluar Akun', 'Sign Out'),
          icon: isIOS26 ? 'chevron.right.2' : Icons.logout_rounded,
          isDestructive: true,
          value: 'logout',
        )
      else
        AdaptivePopupMenuItem<String>(
          label: context.tr('Masuk Cloud', 'Cloud Sign In'),
          icon: isIOS26 ? 'icloud.and.arrow.up' : Icons.cloud_upload_outlined,
          value: 'login',
        ),
    ];

    final appBarActions = <AdaptiveAppBarAction>[
      AdaptiveAppBarAction(
        iosSymbol: unreadCount > 0 ? 'bell.badge.fill' : 'bell.fill',
        icon: unreadCount > 0
            ? Icons.notifications_active_rounded
            : Icons.notifications_none_rounded,
        label: context.tr('Notifikasi', 'Notifications'),
        spacerAfter: ToolbarSpacerType.fixed,
        onPressed: () {
          if (!requireLoginForFeature(
            context,
            ref,
            featureName: context.tr('Notifikasi', 'Notifications'),
          )) {
            return;
          }
          context.push('/notifications');
        },
      ),
      AdaptiveAppBarAction(
        iosSymbol: 'ellipsis',
        icon: Icons.more_horiz_rounded,
        label: context.tr('Lainnya', 'More'),
        menuItems: moreMenuItems,
        onMenuItemSelected: (_, item) {
          final v = item.value;
          if (v is String) _handleMoreMenuSelection(v);
        },
      ),
    ];

    final homeLabel = context.tr('Beranda', 'Home');
    final transactionsLabel = context.tr('Transaksi', 'Transactions');
    final budgetsLabel = context.tr('Anggaran', 'Budgets');
    final walletsLabel = context.tr('Dompet', 'Wallets');

    final bottomDestinations = <AdaptiveNavigationDestination>[
      AdaptiveNavigationDestination(
        icon: isIOS26 ? 'house' : AdaptiveIcons.resolve('house'),
        selectedIcon:
            isIOS26 ? 'house.fill' : AdaptiveIcons.resolve('house.fill'),
        label: homeLabel,
      ),
      AdaptiveNavigationDestination(
        icon: isIOS26
            ? 'arrow.left.arrow.right'
            : AdaptiveIcons.resolve('arrow.left.arrow.right'),
        label: transactionsLabel,
      ),
      AdaptiveNavigationDestination(
        icon: isIOS26 ? 'timer' : AdaptiveIcons.resolve('timer'),
        selectedIcon: isIOS26 ? 'timer' : AdaptiveIcons.resolve('timer.fill'),
        label: budgetsLabel,
      ),
      AdaptiveNavigationDestination(
        icon: isIOS26 ? 'wallet.pass' : AdaptiveIcons.resolve('wallet.pass'),
        selectedIcon: isIOS26
            ? 'wallet.pass.fill'
            : AdaptiveIcons.resolve('wallet.pass.fill'),
        label: walletsLabel,
      ),
    ];

    Widget contentArea = NotificationListener<ScrollNotification>(
      onNotification: _handleScrollNotification,
      child: widget.navigationShell,
    );

    if (isMedium) {
      contentArea = Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppSpacing.contentMaxConstraint,
          ),
          child: contentArea,
        ),
      );
    } else if (isExpanded) {
      contentArea = Row(
        children: [
          NavigationRail(
            backgroundColor: c.surface,
            selectedIndex: currentTab,
            onDestinationSelected: _onTabTapped,
            labelType: NavigationRailLabelType.all,
            selectedIconTheme: IconThemeData(color: c.brand),
            selectedLabelTextStyle: TextStyle(
              color: c.brand,
              fontWeight: FontWeight.w600,
            ),
            destinations: [
              NavigationRailDestination(
                icon: Icon(AdaptiveIcons.resolve('house')),
                selectedIcon: Icon(AdaptiveIcons.resolve('house.fill')),
                label: Text(homeLabel),
              ),
              NavigationRailDestination(
                icon: Icon(AdaptiveIcons.resolve('arrow.left.arrow.right')),
                label: Text(transactionsLabel),
              ),
              NavigationRailDestination(
                icon: Icon(AdaptiveIcons.resolve('timer')),
                selectedIcon: Icon(AdaptiveIcons.resolve('timer.fill')),
                label: Text(budgetsLabel),
              ),
              NavigationRailDestination(
                icon: Icon(AdaptiveIcons.resolve('wallet.pass')),
                selectedIcon: Icon(AdaptiveIcons.resolve('wallet.pass.fill')),
                label: Text(walletsLabel),
              ),
            ],
          ),
          VerticalDivider(width: 1, thickness: 1, color: c.divider),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: contentArea,
              ),
            ),
          ),
        ],
      );
    }

    final bottomSafe = MediaQuery.paddingOf(context).bottom;
    final fabBottomOffset = isExpanded
        ? 24.0
        : (isIOS26 ? (bottomSafe + 70.0) : 16.0);

    return AdaptiveScaffold(
      backgroundColor: c.background,
      tabBarHidden: isModalOpen,
      minimizeBehavior: TabBarMinimizeBehavior.never,
      appBar: AdaptiveAppBar(
        useNativeToolbar: true,
        title: '',
        actions: appBarActions,
      ),
      bottomNavigationBar: isExpanded
          ? null
          : AdaptiveBottomNavigationBar(
              useNativeBottomBar: true,
              selectedIndex: currentTab,
              selectedItemColor: c.brand,
              unselectedItemColor: c.muted,
              items: bottomDestinations,
              onTap: _onTabTapped,
            ),
      body: Stack(
        children: [
          Positioned.fill(child: contentArea),
          // Unmount native UiKitView FAB while modal sheet is open to prevent bleed-through
          if (!isModalOpen)
            Positioned(
              right: AppSpacing.screenPadding,
              bottom: fabBottomOffset,
              child: ZetraxFab(
                visible: _fabVisibleByScroll && !keyboardOpen,
                onActionSelected: _handleQuickAdd,
              ),
            ),
        ],
      ),
    );
  }
}
