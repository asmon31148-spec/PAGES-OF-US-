import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../providers/theme_provider.dart';
import '../../../../widgets/editorial_ui.dart';
import '../../theme/glass_tokens.dart';

/// Theme-aware elevated card used across Music & Listen Together screens.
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
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;

    final baseSurface = palette.flatSurfaceColor(isDark);
    final resolvedColor = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.16 : 0.10),
            baseSurface,
          )
        : null;

    if (customBorder == null && borderRadius == null) {
      Widget card = EditorialCard(
        radius: radius,
        padding: padding ?? const EdgeInsets.all(16),
        margin: (width != null || height != null) ? null : margin,
        color: resolvedColor,
        borderColor: borderColor,
        onTap: onTap,
        child: child,
      );
      if (width != null || height != null) {
        card = Container(
          width: width,
          height: height,
          margin: margin,
          child: card,
        );
      }
      return card;
    }

    final effectiveRadius = borderRadius ?? BorderRadius.circular(radius);
    final border = customBorder ??
        Border.all(
          color: borderColor ?? palette.crispBorderColor(isDark),
          width: GlassTokens.borderWidth,
        );

    final Widget content = Container(
      width: width,
      height: height,
      margin: margin,
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: resolvedColor ?? baseSurface,
        borderRadius: effectiveRadius,
        border: border,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      return RepaintBoundary(
        child: TactileTap(
          onTap: onTap,
          child: content,
        ),
      );
    }

    return RepaintBoundary(child: content);
  }
}
