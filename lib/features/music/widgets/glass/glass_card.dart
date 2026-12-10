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
    final stitched = palette.useStitchedBorder;

    final effectiveRadius = borderRadius ?? BorderRadius.circular(radius);
    final baseSurface = palette.flatSurfaceColor(isDark);
    final solidBase = tintColor != null
        ? Color.alphaBlend(
            tintColor!.withValues(alpha: isDark ? 0.16 : 0.10),
            baseSurface,
          )
        : baseSurface;

    final border = customBorder ??
        (borderColor != null
            ? Border.all(color: borderColor!, width: GlassTokens.borderWidth)
            : Border.all(
                color: palette.crispBorderColor(isDark).withValues(
                  alpha: stitched ? 0.42 : 1.0,
                ),
                width: GlassTokens.borderWidth,
              ));

    Widget innerContainer = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: solidBase,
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

    if (stitched && customBorder == null && borderColor == null) {
      innerContainer = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: palette.crispBorderColor(isDark).withValues(alpha: 0.75),
          radius: radius,
        ),
        child: innerContainer,
      );
    }

    final Widget content = Container(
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
        child: TactileTap(
          onTap: onTap,
          child: content,
        ),
      );
    }

    return RepaintBoundary(child: content);
  }
}
