import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';

/// Tactile press-scale wrapper providing smooth spring-like interactive feedback
/// on cards, color swatches, and action tiles while honoring `reduceMotion`.
class InteractiveTapScale extends StatefulWidget {
  const InteractiveTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.965,
    this.enableHaptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final bool enableHaptic;

  @override
  State<InteractiveTapScale> createState() => _InteractiveTapScaleState();
}

class _InteractiveTapScaleState extends State<InteractiveTapScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value || widget.onTap == null) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = context.reduceMotion;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap != null ? (_) => _setPressed(true) : null,
      onTapUp: widget.onTap != null ? (_) => _setPressed(false) : null,
      onTapCancel: widget.onTap != null ? () => _setPressed(false) : null,
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptic) {
                HapticFeedback.selectionClick();
              }
              widget.onTap!();
            },
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? widget.pressedScale : 1.0,
        duration: reduceMotion
            ? Duration.zero
            : Duration(milliseconds: _pressed ? 110 : 240),
        curve: _pressed ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// Lightweight GPU-composited entrance animation for grouped sections.
/// Uses [FadeTransition] + [SlideTransition] (hardware composited, zero `saveLayer`
/// jank) inside a [RepaintBoundary] so page push transitions stay locked at 60–120fps.
class StaggeredEntrance extends StatefulWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  State<StaggeredEntrance> createState() => _StaggeredEntranceState();
}

class _StaggeredEntranceState extends State<StaggeredEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    // Skip the entrance animation while a page-push transition is running so the
    // route slide stays smooth; content simply appears with the page.
    final routeAnim = ModalRoute.of(context)?.animation;
    final transitioning = routeAnim != null &&
        routeAnim.status != AnimationStatus.completed;
    if (transitioning) {
      _controller.value = 1.0;
    } else {
      _controller.forward();
    }
  }

  @override
  void initState() {
    super.initState();
    final durationMs = 170 + (widget.index.clamp(0, 6) * 22);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: durationMs),
    );
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _fade = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
    _slide = Tween<Offset>(
      begin: const Offset(0, 0.025),
      end: Offset.zero,
    ).animate(curved);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return widget.child;
    return RepaintBoundary(
      child: FadeTransition(
        opacity: _fade,
        child: SlideTransition(
          position: _slide,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Stateful tab branch container that preserves each tab's RenderObject & state
/// without reparenting/remounting when switching tabs, wrapped in [RepaintBoundary]
/// for smooth 60–120fps tab switches.
class AnimatedBranchContainer extends StatefulWidget {
  const AnimatedBranchContainer({
    super.key,
    required this.currentIndex,
    required this.children,
  });

  final int currentIndex;
  final List<Widget> children;

  @override
  State<AnimatedBranchContainer> createState() =>
      _AnimatedBranchContainerState();
}

class _AnimatedBranchContainerState extends State<AnimatedBranchContainer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
      value: 1.0,
    );
    _fadeAnim = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void didUpdateWidget(covariant AnimatedBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != oldWidget.currentIndex) {
      if (context.reduceMotion) {
        _controller.value = 1.0;
      } else {
        _controller.forward(from: 0.45);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < widget.children.length; i++)
          Offstage(
            offstage: i != widget.currentIndex,
            child: TickerMode(
              enabled: i == widget.currentIndex,
              child: RepaintBoundary(
                child: FadeTransition(
                  opacity: i == widget.currentIndex
                      ? _fadeAnim
                      : const AlwaysStoppedAnimation<double>(1.0),
                  child: widget.children[i],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Builds interactive swipe-back `CupertinoPage` on iOS/macOS (supporting finger-driven
/// edge-swipe pop with parallax) and smooth scale-fade transitions on Android/root transitions.
Page<T> buildInteractivePage<T>({
  required GoRouterState state,
  required Widget child,
  bool isFadeScale = false,
}) {
  if (!isFadeScale && PlatformInfo.isIOS) {
    return CupertinoPage<T>(
      key: state.pageKey,
      child: child,
    );
  }

  return CustomTransitionPage<T>(
    key: state.pageKey,
    child: RepaintBoundary(child: child),
    transitionDuration: const Duration(milliseconds: 220),
    reverseTransitionDuration: const Duration(milliseconds: 190),
    transitionsBuilder: (context, animation, secondaryAnimation, pageChild) {
      if (context.reduceMotion) return pageChild;
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      if (isFadeScale) {
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: pageChild,
          ),
        );
      }
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.06, 0),
            end: Offset.zero,
          ).animate(curved),
          child: pageChild,
        ),
      );
    },
  );
}
