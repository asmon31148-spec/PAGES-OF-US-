import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/glass_tokens.dart';

/// Reusable Apple iOS 26 Liquid Glass Button with spring touch scale animation
class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final Color? tint;
  final Color? tintColor;
  final Color? borderColor;
  final double? width;
  final double? height;
  final bool isCircle;

  const GlassButton({
    super.key,
    required this.child,
    required this.onTap,
    this.padding,
    this.radius = GlassTokens.radiusPill,
    this.tint,
    this.tintColor,
    this.borderColor,
    this.width,
    this.height,
    this.isCircle = false,
  });

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 120),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails _) {
    _animController.forward();
  }

  void _onTapUp(TapUpDetails _) {
    _animController.reverse();
    HapticFeedback.lightImpact();
    widget.onTap();
  }

  void _onTapCancel() {
    _animController.reverse();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveTint = widget.tintColor ?? widget.tint;
    final effectiveBorder = widget.borderColor != null
        ? Border.all(color: widget.borderColor!, width: GlassTokens.borderWidth)
        : Border.all(
            color: isDark
                ? GlassTokens.glassBorder
                : Colors.black.withValues(alpha: 0.12),
            width: GlassTokens.borderWidth,
          );

    final LinearGradient effectiveGradient;
    if (effectiveTint != null) {
      effectiveGradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: isDark
            ? [
                effectiveTint.withValues(alpha: 0.35),
                effectiveTint.withValues(alpha: 0.15),
              ]
            : [
                effectiveTint.withValues(alpha: 0.20),
                effectiveTint.withValues(alpha: 0.10),
              ],
      );
    } else if (isDark) {
      effectiveGradient = GlassTokens.glassGradient;
    } else {
      effectiveGradient = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFF3EFE8),
        ],
      );
    }

    return RepaintBoundary(
      child: GestureDetector(
        onTapDown: _onTapDown,
        onTapUp: _onTapUp,
        onTapCancel: _onTapCancel,
        behavior: HitTestBehavior.opaque,
        child: AnimatedBuilder(
          animation: _scaleAnimation,
          builder: (context, child) => Transform.scale(
            scale: _scaleAnimation.value,
            child: child,
          ),
          child: Container(
            width: widget.width,
            height: widget.height,
            padding: widget.padding ??
                (widget.width != null || widget.isCircle
                    ? EdgeInsets.zero
                    : const EdgeInsets.symmetric(horizontal: 16, vertical: 10)),
            decoration: BoxDecoration(
              gradient: effectiveGradient,
              borderRadius: widget.isCircle ? null : BorderRadius.circular(widget.radius),
              border: effectiveBorder,
              shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.06),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Center(child: widget.child),
          ),
        ),
      ),
    );
  }
}
