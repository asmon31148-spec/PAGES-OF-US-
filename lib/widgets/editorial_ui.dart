import 'dart:math' as math;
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
  final BorderRadius? borderRadius;
  final double strokeWidth;
  final double dashLength;
  final double dashGap;
  final double inset;

  const StitchedBorderPainter({
    required this.color,
    this.radius = 22.0,
    this.borderRadius,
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

    final RRect rrect;
    if (borderRadius != null) {
      Radius shrink(Radius r) =>
          Radius.circular((r.x - inset * 0.6).clamp(2.0, r.x));
      rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: shrink(borderRadius!.topLeft),
        topRight: shrink(borderRadius!.topRight),
        bottomLeft: shrink(borderRadius!.bottomLeft),
        bottomRight: shrink(borderRadius!.bottomRight),
      );
    } else {
      rrect = RRect.fromRectAndRadius(
        rect,
        Radius.circular((radius - inset * 0.6).clamp(4.0, radius)),
      );
    }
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
      oldDelegate.borderRadius != borderRadius ||
      oldDelegate.inset != inset;
}

/// Paints subtle woven linen fabric texture inside cards for Embroidered Garden.
class _LinenCardTexturePainter extends CustomPainter {
  final Color threadColor;
  final double radius;

  const _LinenCardTexturePainter({
    required this.threadColor,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    final p = Paint()
      ..color = threadColor
      ..strokeWidth = 0.6;
    for (double x = 0; x < size.width; x += 11.0) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y < size.height; y += 11.0) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LinenCardTexturePainter oldDelegate) =>
      oldDelegate.threadColor != threadColor || oldDelegate.radius != radius;
}

/// Paints subtle horizontal notebook ruled lines inside answer/note cards.
class _RuledPaperPainter extends CustomPainter {
  final Color lineColor;
  final double radius;

  const _RuledPaperPainter({
    required this.lineColor,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    final p = Paint()
      ..color = lineColor
      ..strokeWidth = 0.8;
    for (double y = 24; y < size.height - 6; y += 22) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RuledPaperPainter oldDelegate) =>
      oldDelegate.lineColor != lineColor || oldDelegate.radius != radius;
}

/// Paints cute heart flourishes at the 4 corners of Kawaii Blush cards.
class _KawaiiCornerFramePainter extends CustomPainter {
  final Color color;
  final double radius;

  const _KawaiiCornerFramePainter({
    required this.color,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    void drawCornerHeart(Offset c, double s) {
      final p = Paint()..color = color;
      canvas.drawCircle(Offset(c.dx - s * 0.3, c.dy - s * 0.14), s * 0.34, p);
      canvas.drawCircle(Offset(c.dx + s * 0.3, c.dy - s * 0.14), s * 0.34, p);
      final tri = Path()
        ..moveTo(c.dx - s * 0.62, c.dy - s * 0.04)
        ..lineTo(c.dx, c.dy + s * 0.65)
        ..lineTo(c.dx + s * 0.62, c.dy - s * 0.04)
        ..close();
      canvas.drawPath(tri, p);
    }

    const pad = 11.0;
    drawCornerHeart(const Offset(pad, pad), 4.6);
    drawCornerHeart(Offset(size.width - pad, pad), 4.6);
    drawCornerHeart(Offset(pad, size.height - pad), 4.6);
    drawCornerHeart(Offset(size.width - pad, size.height - pad), 4.6);
  }

  @override
  bool shouldRepaint(covariant _KawaiiCornerFramePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// Paints 3 stacked file-folder tabs above a Scrapbook Journal card.
class _ScrapbookFolderTabsPainter extends CustomPainter {
  final bool isDark;
  final Color borderColor;

  const _ScrapbookFolderTabsPainter({
    required this.isDark,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final tabColors = isDark
        ? [
            const Color(0xFF393134),
            const Color(0xFF2D3C33),
            const Color(0xFF422C36),
          ]
        : [
            const Color(0xFFE7D9C6),
            const Color(0xFFC8D7C9),
            const Color(0xFFE8C8D2),
          ];

    // Subtle stacked folder sheets peeking on left, right, and bottom
    final backSheetPaint = Paint()
      ..color = (isDark ? const Color(0xFF2F282B) : const Color(0xFFE4D8C9))
          .withValues(alpha: 0.72);
    final backSheetBorder = Paint()
      ..color = borderColor.withValues(alpha: isDark ? 0.35 : 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    final backRRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(-4, 15, size.width + 8, size.height - 10),
      const Radius.circular(24),
    );
    canvas.drawRRect(backRRect, backSheetPaint);
    canvas.drawRRect(backRRect, backSheetBorder);

    // 3 full-width connected file-folder tabs across the top edge
    final tabW = (size.width - 28) / 3.0;
    double x = 14.0;
    for (int i = 0; i < 3; i++) {
      final path = Path()
        ..moveTo(x - 4, 24)
        ..lineTo(x + 4, 4)
        ..quadraticBezierTo(x + 6, 0.5, x + 12, 0.5)
        ..lineTo(x + tabW - 12, 0.5)
        ..quadraticBezierTo(x + tabW - 6, 0.5, x + tabW - 4, 4)
        ..lineTo(x + tabW + 4, 24)
        ..close();
      canvas.drawShadow(
        path,
        Colors.black.withValues(alpha: isDark ? 0.38 : 0.12),
        3.0,
        false,
      );
      canvas.drawPath(path, Paint()..color = tabColors[i]);
      canvas.drawPath(
        path,
        Paint()
          ..color = borderColor.withValues(alpha: isDark ? 0.42 : 0.48)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9,
      );
      x += tabW;
    }
  }

  @override
  bool shouldRepaint(covariant _ScrapbookFolderTabsPainter oldDelegate) =>
      oldDelegate.isDark != isDark || oldDelegate.borderColor != borderColor;
}

/// Perforated postage-stamp or cloud sticker badge for Day Counter & status tags.
class ThemedDayBadge extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const ThemedDayBadge({
    super.key,
    required this.label,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);
    final style = palette.surfaceStyle;

    Widget badge;
    if (style == ThemeSurfaceStyle.scrapbook) {
      final bg = isDark ? const Color(0xFF4B3C30) : const Color(0xFFE8CFA3);
      final fg = isDark ? const Color(0xFFF6E7CE) : const Color(0xFF3D2E22);
      badge = CustomPaint(
        painter: _PostageStampPainter(
          fillColor: bg,
          borderColor: isDark ? const Color(0xFF7B634E) : const Color(0xFFC7A876),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
              letterSpacing: 0.2,
            ),
          ),
        ),
      );
    } else if (style == ThemeSurfaceStyle.kawaiiBlush) {
      final bg = isDark ? const Color(0xFF472B3C) : const Color(0xFFFFF4E8);
      final fg = isDark ? const Color(0xFFFFD6E4) : const Color(0xFF5A3344);
      badge = CustomPaint(
        painter: _CloudStickerPainter(
          fillColor: bg,
          borderColor: palette.stitchColor ?? palette.accentColor,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      );
    } else {
      final bg = palette.resolvedBadgeBg(isDark);
      final fg = palette.resolvedBadgeText;
      badge = CustomPaint(
        foregroundPainter: palette.useStitchedBorder
            ? StitchedBorderPainter(
                color: palette.crispBorderColor(isDark).withValues(alpha: 0.78),
                radius: 14,
                inset: 2.5,
                dashLength: 3.5,
                dashGap: 2.5,
                strokeWidth: 0.9,
              )
            : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: palette.crispBorderColor(isDark).withValues(alpha: 0.55),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
            ),
          ),
        ),
      );
    }

    if (onTap == null) return badge;
    return TactileTap(onTap: onTap, child: badge);
  }
}

class _PostageStampPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  const _PostageStampPainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(
      Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
      const Radius.circular(6),
    );
    final shadowPath = Path()..addRRect(outer);
    canvas.drawShadow(shadowPath, Colors.black.withValues(alpha: 0.16), 3.0, false);
    canvas.drawRRect(outer, Paint()..color = fillColor);
    // Subtle inner kraft stamp frame
    final inner = RRect.fromRectAndRadius(
      Rect.fromLTWH(3.5, 3.5, size.width - 7, size.height - 7),
      const Radius.circular(3.5),
    );
    canvas.drawRRect(
      inner,
      Paint()
        ..color = borderColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9,
    );
  }

  @override
  bool shouldRepaint(covariant _PostageStampPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor || oldDelegate.borderColor != borderColor;
}

class _CloudStickerPainter extends CustomPainter {
  final Color fillColor;
  final Color borderColor;

  const _CloudStickerPainter({
    required this.fillColor,
    required this.borderColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Rect.fromLTWH(1, 2, size.width - 2, size.height - 4),
      const Radius.circular(16),
    );
    canvas.drawRRect(rrect, Paint()..color = fillColor);
    // Cute scalloped cloud puffs on top
    final puffPaint = Paint()..color = fillColor;
    canvas.drawCircle(Offset(size.width * 0.28, 5), 6, puffPaint);
    canvas.drawCircle(Offset(size.width * 0.52, 4), 7, puffPaint);
    canvas.drawCircle(Offset(size.width * 0.74, 5), 6, puffPaint);
    canvas.drawRRect(
      rrect,
      Paint()
        ..color = borderColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1,
    );
  }

  @override
  bool shouldRepaint(covariant _CloudStickerPainter oldDelegate) =>
      oldDelegate.fillColor != fillColor || oldDelegate.borderColor != borderColor;
}

/// Clean elevated editorial card with per-theme craft (linen weave, scrapbook folder tabs,
/// ruled paper lines, kawaii corner-heart dashed frame, or crisp 3D elevation).
class EditorialCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final bool showFolderTabs;
  final bool showRuledLines;

  const EditorialCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.radius = 22,
    this.onTap,
    this.color,
    this.borderColor,
    this.showFolderTabs = false,
    this.showRuledLines = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);

    final bg = color ?? palette.flatSurfaceColor(isDark);
    final border = borderColor ?? palette.crispBorderColor(isDark);
    final stitched = palette.useStitchedBorder;
    final style = palette.surfaceStyle;
    final isClean = style == ThemeSurfaceStyle.clean;

    final topTone = isDark
        ? Color.alphaBlend(Colors.white.withValues(alpha: 0.055), bg)
        : Color.alphaBlend(Colors.white.withValues(alpha: 0.52), bg);
    final bottomTone = isDark
        ? bg
        : Color.alphaBlend(palette.specularBorderColor.withValues(alpha: 0.18), bg);

    Widget content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: isClean ? bg : null,
        gradient: isClean
            ? null
            : LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [topTone, bg, bottomTone],
                stops: const [0.0, 0.45, 1.0],
              ),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: stitched
              ? border.withValues(alpha: 0.45)
              : border.withValues(alpha: isDark ? 0.48 : 0.85),
          width: isClean ? 1.0 : 1.0,
        ),
        boxShadow: isDark
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.48),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.white.withValues(alpha: 0.045),
                  blurRadius: 1,
                  offset: const Offset(0, -1),
                ),
              ]
            : [
                BoxShadow(
                  color: (style == ThemeSurfaceStyle.kawaiiBlush
                          ? const Color(0xFFD96B90)
                          : const Color(0xFF3E3024))
                      .withValues(alpha: isClean ? 0.06 : 0.11),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 5,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );

    if (style == ThemeSurfaceStyle.stitchedLinen) {
      content = CustomPaint(
        painter: _LinenCardTexturePainter(
          threadColor: (isDark ? Colors.white : const Color(0xFF5D4E3E))
              .withValues(alpha: isDark ? 0.032 : 0.042),
          radius: radius,
        ),
        child: content,
      );
    }

    if (showRuledLines) {
      content = CustomPaint(
        painter: _RuledPaperPainter(
          lineColor: palette.secondaryText.withValues(alpha: isDark ? 0.16 : 0.14),
          radius: radius,
        ),
        child: content,
      );
    }

    if (stitched) {
      content = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: border.withValues(alpha: isDark ? 0.78 : 0.82),
          radius: radius,
        ),
        child: content,
      );
    }

    if (style == ThemeSurfaceStyle.kawaiiBlush) {
      content = CustomPaint(
        foregroundPainter: _KawaiiCornerFramePainter(
          color: (palette.stitchColor ?? palette.accentColor)
              .withValues(alpha: isDark ? 0.65 : 0.58),
          radius: radius,
        ),
        child: content,
      );
    }

    if (showFolderTabs && style == ThemeSurfaceStyle.scrapbook) {
      content = CustomPaint(
        painter: _ScrapbookFolderTabsPainter(
          isDark: isDark,
          borderColor: border,
        ),
        child: Padding(
          padding: const EdgeInsets.only(top: 15),
          child: content,
        ),
      );
    }

    final boundedContent = RepaintBoundary(child: content);

    if (onTap == null) {
      return margin != null
          ? Padding(padding: margin!, child: boundedContent)
          : boundedContent;
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: TactileTap(
        onTap: onTap,
        child: boundedContent,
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
