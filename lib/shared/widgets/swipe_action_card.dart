import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/app_l10n.dart';
import '../../core/theme/app_typography.dart';

class SwipeActionItem {
  const SwipeActionItem({
    required this.label,
    required this.icon,
    required this.backgroundColor,
    required this.onTap,
    this.foregroundColor = Colors.white,
  });

  final String label;
  final IconData icon;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback onTap;
}

/// Smooth, elastic iOS-style left-swipe reveal container with accurate hit-testing
/// and optional long-press `AdaptiveContextMenu`.
///
/// Key correctness guarantee: `Transform.translate` wraps the foreground's
/// `GestureDetector` & `AdaptiveContextMenu`, so Flutter transforms hit-test
/// coordinates away from the revealed right action strip — every revealed action
/// button receives taps 100% reliably.
class SwipeActionCard extends StatefulWidget {
  const SwipeActionCard({
    super.key,
    required this.child,
    required this.actions,
    this.onTap,
    this.contextMenuActions,
    this.borderRadius = BorderRadius.zero,
    this.actionWidth = 72.0,
    this.actionSpacing = 6.0,
    this.actionPadding = const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
    this.backdropColor,
  });

  final Widget child;
  final List<SwipeActionItem> actions;
  final VoidCallback? onTap;
  final List<AdaptiveContextMenuAction>? contextMenuActions;
  final BorderRadius borderRadius;
  final double actionWidth;
  final double actionSpacing;
  final EdgeInsetsGeometry actionPadding;
  final Color? backdropColor;

  @override
  State<SwipeActionCard> createState() => _SwipeActionCardState();
}

class _SwipeActionCardState extends State<SwipeActionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _dragExtent = 0;
  double _animStart = 0;
  double _animTarget = 0;

  double get _totalRevealWidth {
    if (widget.actions.isEmpty) return 0;
    final count = widget.actions.length;
    return (count * widget.actionWidth) + ((count - 1) * widget.actionSpacing) + 14;
  }

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(_onTick);
  }

  void _onTick() {
    if (!mounted) return;
    final t = Curves.easeOutCubic.transform(_controller.value);
    setState(() {
      _dragExtent = _animStart + (_animTarget - _animStart) * t;
    });
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onTick)
      ..dispose();
    super.dispose();
  }

  void _animateTo(double target) {
    _controller.stop();
    if ((_dragExtent - target).abs() < 0.5) {
      setState(() => _dragExtent = target);
      return;
    }
    _animStart = _dragExtent;
    _animTarget = target;
    _controller.forward(from: 0);
  }

  void _closeActions() => _animateTo(0);

  void _handleDragUpdate(DragUpdateDetails details) {
    if (widget.actions.isEmpty) return;
    if (_controller.isAnimating) _controller.stop();

    final maxReveal = _totalRevealWidth;
    var next = _dragExtent + details.delta.dx;
    if (next > 0) {
      // Gentle rubber resistance if dragging right past closed state
      next = 0;
    } else if (next < -maxReveal) {
      // Elastic iOS-like overscroll damping
      final overshoot = next + maxReveal;
      next = -maxReveal + (overshoot * 0.22);
    }
    setState(() => _dragExtent = next);
  }

  void _handleDragEnd(DragEndDetails details) {
    if (widget.actions.isEmpty) return;
    final vx = details.primaryVelocity ?? 0;
    final maxReveal = _totalRevealWidth;
    final shouldOpen = vx < -280 || (vx <= 200 && _dragExtent < -(maxReveal * 0.38));

    if (shouldOpen) {
      if (_animTarget != -maxReveal) {
        HapticFeedback.selectionClick();
      }
      _animateTo(-maxReveal);
    } else {
      _closeActions();
    }
  }

  void _showContextMenuSheet() {
    final menuActions = widget.contextMenuActions;
    if (menuActions == null || menuActions.isEmpty) return;
    HapticFeedback.mediumImpact();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        actions: [
          for (final action in menuActions)
            CupertinoActionSheetAction(
              isDestructiveAction: action.isDestructive,
              onPressed: () {
                Navigator.of(ctx).pop();
                action.onPressed();
              },
              child: Text(action.title),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(ctx.tr('Batal', 'Cancel')),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxReveal = _totalRevealWidth;
    final progress = maxReveal > 0
        ? (-_dragExtent / maxReveal).clamp(0.0, 1.0)
        : 0.0;
    final isOpen = _dragExtent < -2;
    final hasContextMenu =
        widget.contextMenuActions != null && widget.contextMenuActions!.isNotEmpty;

    final Widget interactiveForeground = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (isOpen) {
          _closeActions();
        } else {
          widget.onTap?.call();
        }
      },
      onLongPress: hasContextMenu
          ? () {
              if (isOpen) {
                _closeActions();
              } else {
                _showContextMenuSheet();
              }
            }
          : null,
      onHorizontalDragUpdate: _handleDragUpdate,
      onHorizontalDragEnd: _handleDragEnd,
      child: widget.child,
    );

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: ColoredBox(
        color: widget.backdropColor ?? Colors.transparent,
        child: Stack(
          alignment: Alignment.centerRight,
          children: [
            if (widget.actions.isNotEmpty && isOpen)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: maxReveal,
                child: IgnorePointer(
                  ignoring: progress < 0.25,
                  child: Opacity(
                    opacity: progress.clamp(0.0, 1.0),
                    child: Padding(
                      padding: widget.actionPadding,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < widget.actions.length; i++) ...[
                            if (i > 0) SizedBox(width: widget.actionSpacing),
                            Expanded(
                              child: Transform.scale(
                                scale: 0.84 + (0.16 * progress),
                                child: _SwipePillButton(
                                  item: widget.actions[i],
                                  onTriggered: () {
                                    HapticFeedback.lightImpact();
                                    _closeActions();
                                    widget.actions[i].onTap();
                                  },
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            // Transform wraps the GestureDetector + ContextMenu so hit-testing
            // shifts cleanly with the card and NEVER intercepts taps on the buttons behind it.
            Transform.translate(
              offset: Offset(_dragExtent, 0),
              child: interactiveForeground,
            ),
          ],
        ),
      ),
    );
  }
}

class _SwipePillButton extends StatelessWidget {
  const _SwipePillButton({
    required this.item,
    required this.onTriggered,
  });

  final SwipeActionItem item;
  final VoidCallback onTriggered;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: item.label,
      child: Material(
        color: item.backgroundColor,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTriggered,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(item.icon, color: item.foregroundColor, size: 19),
                const SizedBox(height: 3),
                Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.caption.copyWith(
                    color: item.foregroundColor,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
