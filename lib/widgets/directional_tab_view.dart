import 'package:flutter/material.dart';

/// Displays tabbed screens while preserving state (like IndexedStack) and
/// animates directional horizontal slide-enter / slide-exit transitions
/// whenever [currentIndex] changes.
class DirectionalTabView extends StatefulWidget {
  final int currentIndex;
  final List<Widget> children;
  final Duration duration;

  const DirectionalTabView({
    super.key,
    required this.currentIndex,
    required this.children,
    this.duration = const Duration(milliseconds: 280),
  });

  @override
  State<DirectionalTabView> createState() => _DirectionalTabViewState();
}

class _DirectionalTabViewState extends State<DirectionalTabView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late Animation<double> _animation;
  int _activeIndex = 0;
  int? _previousIndex;
  int _direction = 1; // +1 = forward (slide left), -1 = backward (slide right)

  @override
  void initState() {
    super.initState();
    _activeIndex = widget.currentIndex;
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _previousIndex = null;
        });
      }
    });
  }

  @override
  void didUpdateWidget(covariant DirectionalTabView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currentIndex != _activeIndex) {
      _previousIndex = _activeIndex;
      _direction = widget.currentIndex > _activeIndex ? 1 : -1;
      _activeIndex = widget.currentIndex;
      _controller.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, _) {
        final t = _controller.isAnimating ? _animation.value : 1.0;
        final isTransitioning = _previousIndex != null && _controller.isAnimating;

        return Stack(
          fit: StackFit.expand,
          children: List.generate(widget.children.length, (index) {
            final isCurrent = index == _activeIndex;
            final isPrevious = isTransitioning && index == _previousIndex;

            if (!isCurrent && !isPrevious) {
              return Offstage(
                offstage: true,
                child: TickerMode(
                  enabled: false,
                  child: widget.children[index],
                ),
              );
            }

            if (!isTransitioning && isCurrent) {
              return KeyedSubtree(
                key: ValueKey<int>(index),
                child: TickerMode(
                  enabled: true,
                  child: widget.children[index],
                ),
              );
            }

            // During slide transition:
            // Entering tab slides from +0.20*direction -> 0.0 and fades 0.0 -> 1.0
            // Exiting tab slides from 0.0 -> -0.16*direction and fades 1.0 -> 0.0
            final double dx = isCurrent
                ? (1.0 - t) * 0.20 * _direction
                : -t * 0.16 * _direction;
            final double opacity = isCurrent
                ? Curves.easeOut.transform(t)
                : (1.0 - Curves.easeIn.transform(t));

            return IgnorePointer(
              ignoring: !isCurrent,
              child: FractionalTranslation(
                translation: Offset(dx, 0),
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: TickerMode(
                    enabled: isCurrent,
                    child: widget.children[index],
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }
}
