import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';

/// Theme-aware tactile card sharing the active theme's full depth, gradient,
/// shadows, and surface finish (stitched linen, kawaii corner frame, starlit sky, etc.).
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final Color? tint;
  final VoidCallback? onTap;
  final bool enableBlur;
  final double blurSigma;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.radius = 20.0,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.tint,
    this.onTap,
    this.enableBlur = false,
    this.blurSigma = 0.0,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;

    final resolvedColor = tint != null
        ? Color.alphaBlend(
            tint!.withValues(alpha: isDark ? 0.22 : 0.14),
            palette.flatSurfaceColor(isDark),
          )
        : null;

    Widget card = EditorialCard(
      radius: radius,
      padding: padding ?? const EdgeInsets.all(16),
      margin: (width != null || height != null) ? null : margin,
      color: resolvedColor,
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
}
