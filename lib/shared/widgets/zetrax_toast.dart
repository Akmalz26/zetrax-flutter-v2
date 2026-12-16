import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_spacing.dart';
import '../../core/theme/app_typography.dart';

enum ZetraxToastType { success, error, warning, info }

/// Premium iOS 26 floating pill toast notification for Zetrax:
/// - Floats cleanly above modal sheets, native tab bars, and keyboard via root Overlay
/// - Pure solid surface + semantic icon badge + animated progress bar (zero gradients)
/// - Spring slide/scale entrance (60–120fps GPU-composited) & swipe-up to dismiss
abstract final class ZetraxToast {
  static OverlayEntry? _activeEntry;
  static VoidCallback? _activeDismiss;

  static void dismissCurrent() {
    _activeDismiss?.call();
    _activeDismiss = null;
    try {
      _activeEntry?.remove();
    } catch (_) {}
    _activeEntry = null;
  }

  static void show(
    BuildContext context, {
    required String message,
    ZetraxToastType type = ZetraxToastType.info,
    String? action,
    VoidCallback? onActionPressed,
    Duration duration = const Duration(milliseconds: 2800),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismissCurrent();

    switch (type) {
      case ZetraxToastType.success:
        HapticFeedback.lightImpact();
      case ZetraxToastType.error:
        HapticFeedback.heavyImpact();
      case ZetraxToastType.warning:
        HapticFeedback.mediumImpact();
      case ZetraxToastType.info:
        HapticFeedback.selectionClick();
    }

    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _ZetraxToastOverlay(
        message: message,
        type: type,
        action: action,
        onActionPressed: onActionPressed,
        duration: duration,
        onRegisterDismiss: (fn) => _activeDismiss = fn,
        onDismissed: () {
          if (_activeEntry == entry) {
            _activeEntry = null;
            _activeDismiss = null;
          }
          try {
            entry.remove();
          } catch (_) {}
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _ZetraxToastOverlay extends StatefulWidget {
  const _ZetraxToastOverlay({
    required this.message,
    required this.type,
    required this.duration,
    required this.onDismissed,
    required this.onRegisterDismiss,
    this.action,
    this.onActionPressed,
  });

  final String message;
  final ZetraxToastType type;
  final String? action;
  final VoidCallback? onActionPressed;
  final Duration duration;
  final VoidCallback onDismissed;
  final ValueChanged<VoidCallback> onRegisterDismiss;

  @override
  State<_ZetraxToastOverlay> createState() => _ZetraxToastOverlayState();
}

class _ZetraxToastOverlayState extends State<_ZetraxToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entryController;
  late final Animation<Offset> _slideAnim;
  late final Animation<double> _fadeAnim;
  late final Animation<double> _scaleAnim;
  Timer? _autoDismissTimer;
  bool _dismissing = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 180),
    );

    final curvedIn = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOutBack,
      reverseCurve: Curves.easeInCubic,
    );
    _slideAnim = Tween<Offset>(
      begin: const Offset(0, -1.15),
      end: Offset.zero,
    ).animate(curvedIn);
    _fadeAnim = CurvedAnimation(
      parent: _entryController,
      curve: Curves.easeOut,
      reverseCurve: Curves.easeIn,
    );
    _scaleAnim = Tween<double>(begin: 0.94, end: 1.0).animate(curvedIn);

    widget.onRegisterDismiss(_cancelTimers);
    _entryController.forward();

    _autoDismissTimer = Timer(widget.duration, _dismiss);
  }

  void _cancelTimers() {
    _autoDismissTimer?.cancel();
    _autoDismissTimer = null;
  }

  Future<void> _dismiss() async {
    if (_dismissing || !mounted) return;
    _dismissing = true;
    _cancelTimers();
    try {
      await _entryController.reverse();
    } catch (_) {}
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _cancelTimers();
    _entryController.dispose();
    super.dispose();
  }

  (Color, IconData) _resolveStyle(ZetraxColors c) {
    return switch (widget.type) {
      ZetraxToastType.success => (c.income, CupertinoIcons.checkmark_circle_fill),
      ZetraxToastType.error => (c.expense, CupertinoIcons.xmark_circle_fill),
      ZetraxToastType.warning => (
          c.warning,
          CupertinoIcons.exclamationmark_triangle_fill,
        ),
      ZetraxToastType.info => (c.brand, CupertinoIcons.info_circle_fill),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final isDark = context.isDarkMode;
    final topSafe = MediaQuery.paddingOf(context).top;
    final (accent, icon) = _resolveStyle(c);

    final bgColor = isDark ? const Color(0xFF1E2220) : c.surface;
    final borderColor = accent.withValues(alpha: isDark ? 0.35 : 0.22);

    return Positioned(
      top: topSafe + 10,
      left: 16,
      right: 16,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SlideTransition(
              position: _slideAnim,
              child: FadeTransition(
                opacity: _fadeAnim,
                child: ScaleTransition(
                  scale: _scaleAnim,
                  child: GestureDetector(
                    onTap: _dismiss,
                    onVerticalDragEnd: (details) {
                      if ((details.primaryVelocity ?? 0) < -120) {
                        _dismiss();
                      }
                    },
                    child: Material(
                      color: Colors.transparent,
                      child: Container(
                        decoration: BoxDecoration(
                          color: bgColor,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: borderColor, width: 1.2),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.42 : 0.12,
                              ),
                              blurRadius: 24,
                              spreadRadius: -2,
                              offset: const Offset(0, 10),
                            ),
                            BoxShadow(
                              color: accent.withValues(
                                alpha: isDark ? 0.12 : 0.08,
                              ),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                              child: Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: accent.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(11),
                                    ),
                                    child: Icon(icon, size: 19, color: accent),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      widget.message,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTypography.footnoteEmphasized
                                          .copyWith(
                                        color: c.ink,
                                        height: 1.35,
                                      ),
                                    ),
                                  ),
                                  if (widget.action != null &&
                                      widget.onActionPressed != null) ...[
                                    const SizedBox(width: 10),
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        widget.onActionPressed?.call();
                                        _dismiss();
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: accent,
                                          borderRadius: AppSpacing.brPill,
                                        ),
                                        child: Text(
                                          widget.action!,
                                          style: AppTypography.caption.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            // Clean solid accent strip along bottom edge
                            Container(
                              height: 2.5,
                              color: accent.withValues(alpha: 0.72),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
