import 'dart:ui';
import 'package:flutter/material.dart';
import '../../theme/glass_tokens.dart';

/// Reusable Apple iOS 26 Liquid Glass Card
/// Features stacked BackdropFilter blur, white gradient tint, and bright border rim
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final BorderRadiusGeometry? borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? tintColor;
  final Color? borderColor;
  final double blurSigma;
  final VoidCallback? onTap;
  final Border? customBorder;
  final bool enableBlur;

  const GlassCard({
    super.key,
    required this.child,
    this.radius = GlassTokens.radiusCard,
    this.borderRadius,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.tintColor,
    this.borderColor,
    this.blurSigma = GlassTokens.blurNormal,
    this.onTap,
    this.customBorder,
    this.enableBlur = true,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveRadius = borderRadius ?? BorderRadius.circular(radius);
    final border = customBorder ??
        (borderColor != null
            ? Border.all(color: borderColor!, width: GlassTokens.borderWidth)
            : Border.all(
                color: GlassTokens.glassBorder,
                width: GlassTokens.borderWidth,
              ));

    final solidBase = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: 0.18),
            const Color(0xFF171A23),
          )
        : const Color(0xFF171A23);

    final innerContainer = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: solidBase,
        borderRadius: effectiveRadius,
        border: border,
      ),
      child: child,
    );

    Widget content = Container(
      width: width,
      height: height,
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: effectiveRadius,
      ),
      child: innerContainer,
    );

    if (onTap != null) {
      return RepaintBoundary(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: content,
        ),
      );
    }

    return RepaintBoundary(child: content);
  }
}
