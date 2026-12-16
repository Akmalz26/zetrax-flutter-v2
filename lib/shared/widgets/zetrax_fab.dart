import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_colors.dart';

enum QuickAddAction { manual, transfer, voice, scan }

/// 60×60pt circular Liquid Glass `+` Floating Action Button (`01 · Beranda`, `04 · Tambah cepat`).
///
/// Uses `AdaptivePopupMenuButton.icon` with `PopupButtonStyle.glass` so that on iOS 26+
/// UIKit renders a genuine circular Liquid Glass `UIButton` that opens a native `UIMenu`
/// anchored directly above the button, with automatic Cupertino/Material fallbacks elsewhere.
class ZetraxFab extends StatelessWidget {
  const ZetraxFab({
    super.key,
    required this.visible,
    required this.onActionSelected,
  });

  final bool visible;
  final ValueChanged<QuickAddAction> onActionSelected;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isIOS26 = PlatformInfo.isIOS26OrHigher();
    final reduceMotion = context.reduceMotion;

    final menuItems = <AdaptivePopupMenuEntry>[
      AdaptivePopupMenuDivider(
        title: context.tr('TAMBAH TRANSAKSI', 'ADD TRANSACTION'),
      ),
      AdaptivePopupMenuItem<QuickAddAction>(
        label: 'Manual',
        icon: isIOS26 ? 'pencil' : Icons.edit_outlined,
        value: QuickAddAction.manual,
      ),
      AdaptivePopupMenuItem<QuickAddAction>(
        label: context.tr('Transfer antar dompet', 'Wallet transfer'),
        icon: isIOS26 ? 'arrow.left.arrow.right' : Icons.swap_horiz_rounded,
        value: QuickAddAction.transfer,
      ),
      AdaptivePopupMenuItem<QuickAddAction>(
        label: context.tr('Suara', 'Voice'),
        subtitle: context.tr('Ucapkan transaksi cepat', 'Speak a quick transaction'),
        icon: isIOS26 ? 'mic.fill' : Icons.mic_none_rounded,
        value: QuickAddAction.voice,
      ),
      AdaptivePopupMenuItem<QuickAddAction>(
        label: context.tr('Scan Struk', 'Scan Receipt'),
        subtitle: context.tr('Ekstrak otomatis dari foto', 'Auto-extract from photo'),
        icon: isIOS26 ? 'camera.viewfinder' : Icons.document_scanner_outlined,
        value: QuickAddAction.scan,
      ),
    ];

    Widget button;
    if (isIOS26) {
      button = SizedBox(
        width: 60,
        height: 60,
        child: AdaptivePopupMenuButton.icon<QuickAddAction>(
          icon: 'plus',
          size: 60,
          iconSize: 24,
          tint: c.ink,
          buttonStyle: PopupButtonStyle.glass,
          items: menuItems,
          onSelected: (_, item) {
            if (item.value != null) {
              HapticFeedback.lightImpact();
              onActionSelected(item.value!);
            }
          },
        ),
      );
    } else {
      // Styled elevated circular surface for Android & older iOS with adaptive menu
      button = DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          shape: BoxShape.circle,
          border: Border.all(color: c.divider),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 20,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: SizedBox(
          width: 60,
          height: 60,
          child: AdaptivePopupMenuButton.icon<QuickAddAction>(
            icon: PlatformInfo.isIOS ? CupertinoIcons.add : Icons.add_rounded,
            size: 60,
            iconSize: 28,
            tint: c.ink,
            items: menuItems,
            onSelected: (_, item) {
              if (item.value != null) {
                HapticFeedback.lightImpact();
                onActionSelected(item.value!);
              }
            },
          ),
        ),
      );
    }

    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedScale(
        scale: visible ? 1.0 : 0.75,
        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          child: Semantics(
            button: true,
            label: context.tr('Tambah transaksi', 'Add transaction'),
            child: button,
          ),
        ),
      ),
    );
  }
}
