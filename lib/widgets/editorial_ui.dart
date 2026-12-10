import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/theme/models/theme_palette.dart';
import '../providers/theme_provider.dart';

/// Editorial sub-screen top bar (`‹ Back` + tracked category + `PAGES OF US` / trailing).
class EditorialBackBar extends StatelessWidget {
  final String? sectionLabel;
  final VoidCallback? onBack;
  final Widget? trailing;

  const EditorialBackBar({
    super.key,
    this.sectionLabel,
    this.onBack,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
      child: Row(
        children: [
          Material(
            color: palette.flatSurfaceColor(isDark),
            shape: const StadiumBorder(),
            child: InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                if (onBack != null) {
                  onBack!();
                } else {
                  Navigator.of(context).maybePop();
                }
              },
              customBorder: const StadiumBorder(),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(
                      color: palette.crispBorderColor(isDark),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.chevron_left_rounded,
                      size: 18,
                      color: palette.primaryText,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      'Back',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          if (sectionLabel != null)
            Expanded(
              child: Text(
                sectionLabel!.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.6,
                  color: palette.secondaryText,
                ),
              ),
            )
          else
            const Spacer(),
          if (trailing != null)
            trailing!
          else
            Text(
              'PAGES OF US',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.8,
                color: palette.secondaryText.withValues(alpha: 0.72),
              ),
            ),
        ],
      ),
    );
  }
}

/// Tactile press-down spring scale wrapper for interactive cards, tiles & tabs.
class TactileTap extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;
  final bool enableHaptic;

  const TactileTap({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
    this.enableHaptic = true,
  });

  @override
  State<TactileTap> createState() => _TactileTapState();
}

class _TactileTapState extends State<TactileTap> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null && widget.onLongPress == null
          ? null
          : (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.enableHaptic) HapticFeedback.selectionClick();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress,
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Paints a delicate dashed embroidery thread border inside a rounded rect.
class StitchedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;
  final double strokeWidth;
  final double dashLength;
  final double dashGap;
  final double inset;

  const StitchedBorderPainter({
    required this.color,
    this.radius = 22.0,
    this.strokeWidth = 1.15,
    this.dashLength = 5.0,
    this.dashGap = 3.5,
    this.inset = 4.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      inset,
      inset,
      (size.width - inset * 2).clamp(0.0, size.width),
      (size.height - inset * 2).clamp(0.0, size.height),
    );
    if (rect.width <= 0 || rect.height <= 0) return;

    final rrect = RRect.fromRectAndRadius(
      rect,
      Radius.circular((radius - inset * 0.6).clamp(4.0, radius)),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    for (final metric in path.computeMetrics()) {
      double distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + dashLength).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += dashLength + dashGap;
      }
    }
  }

  @override
  bool shouldRepaint(covariant StitchedBorderPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.inset != inset;
}

/// Clean elevated editorial card with crisp 1px border (or stitched thread border in Set 2).
class EditorialCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;

  const EditorialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = 22,
    this.onTap,
    this.color,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);

    final bg = color ?? palette.flatSurfaceColor(isDark);
    final border = borderColor ?? palette.crispBorderColor(isDark);
    final stitched = palette.useStitchedBorder;

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: stitched ? border.withValues(alpha: 0.42) : border,
          width: 1.0,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.38),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.03),
                  blurRadius: 1,
                  offset: const Offset(0, -1),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: stitched ? 0.075 : 0.055),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.025),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );

    if (stitched) {
      content = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: border.withValues(alpha: isDark ? 0.72 : 0.78),
          radius: radius,
        ),
        child: content,
      );
    }

    if (onTap == null) {
      return margin != null ? Padding(padding: margin!, child: content) : content;
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: TactileTap(
        onTap: onTap,
        child: content,
      ),
    );
  }
}

/// Tactile pill CTA (filled primary or crisp outlined secondary) with press scale.
class EditorialPillButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool outlined;
  final bool expand;
  final Color? accentColor;

  const EditorialPillButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.outlined = false,
    this.expand = false,
    this.accentColor,
  });

  @override
  State<EditorialPillButton> createState() => _EditorialPillButtonState();
}

class _EditorialPillButtonState extends State<EditorialPillButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);
    final primaryFill = widget.accentColor ?? palette.resolvedPrimaryButtonBg;
    final hasCustomSecondary = widget.outlined && palette.secondaryButtonBg != null;
    final stitched = palette.useStitchedBorder;

    final bgColor = widget.onTap == null
        ? palette.mutedTrackColor(isDark)
        : widget.outlined
            ? (hasCustomSecondary
                ? palette.secondaryButtonBg!
                : palette.flatSurfaceColor(isDark))
            : primaryFill;

    final fgColor = widget.onTap == null
        ? palette.secondaryText
        : (widget.outlined && !hasCustomSecondary)
            ? palette.primaryText
            : ThemePalette.contrastTextOn(bgColor);

    final borderSide = widget.outlined && !hasCustomSecondary
        ? BorderSide(color: palette.crispBorderColor(isDark), width: 1)
        : BorderSide.none;

    Widget pill = Material(
      color: bgColor,
      shape: StadiumBorder(side: borderSide),
      child: InkWell(
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onHighlightChanged: (v) {
          if (mounted) setState(() => _pressed = v);
        },
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
          child: Row(
            mainAxisSize:
                widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (widget.icon != null) ...[
                Icon(widget.icon, size: 17, color: fgColor),
                const SizedBox(width: 7),
              ],
              Flexible(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.1,
                    color: fgColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (stitched) {
      pill = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: fgColor.withValues(alpha: isDark ? 0.35 : 0.28),
          radius: 26,
          inset: 3.5,
          dashLength: 4.0,
          dashGap: 3.0,
          strokeWidth: 1.0,
        ),
        child: pill,
      );
    }

    final child = AnimatedScale(
      scale: _pressed ? 0.965 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: pill,
    );

    return widget.expand
        ? SizedBox(width: double.infinity, child: child)
        : child;
  }
}
