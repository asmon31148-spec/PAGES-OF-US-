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

        // Hardware-accelerated SlideTransition + FadeTransition (zero saveLayer / rebuilds)
        final slideAnim = Tween<Offset>(
          begin: isCurrent ? Offset(0.18 * _direction, 0) : Offset.zero,
          end: isCurrent ? Offset.zero : Offset(-0.14 * _direction, 0),
        ).animate(_animation);

        final fadeAnim = isCurrent
            ? _animation
            : Tween<double>(begin: 1.0, end: 0.0).animate(_animation);

        return IgnorePointer(
          ignoring: !isCurrent,
          child: SlideTransition(
            position: slideAnim,
            child: FadeTransition(
              opacity: fadeAnim,
              child: TickerMode(
                enabled: isCurrent,
                child: widget.children[index],
              ),
            ),
          ),
        );
      }),
    );
  }
}
