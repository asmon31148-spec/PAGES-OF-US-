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

/// Clean elevated editorial card with crisp 1px border & subtle light-mode lift.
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

    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: border, width: 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: child,
    );

    if (onTap == null) {
      return margin != null ? Padding(padding: margin!, child: content) : content;
    }

    return Padding(
      padding: margin ?? EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(radius),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap!();
          },
          borderRadius: BorderRadius.circular(radius),
          child: content,
        ),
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
    final accent = widget.accentColor ?? palette.accentColor;

    final bgColor = widget.outlined
        ? palette.flatSurfaceColor(isDark)
        : (widget.onTap == null ? palette.mutedTrackColor(isDark) : accent);
    final fgColor = widget.outlined
        ? palette.primaryText
        : (widget.onTap == null
            ? palette.secondaryText
            : palette.onAccentText);
    final borderSide = widget.outlined
        ? BorderSide(color: palette.crispBorderColor(isDark), width: 1)
        : BorderSide.none;

    final child = AnimatedScale(
      scale: _pressed ? 0.97 : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOut,
      child: Material(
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
      ),
    );

    return widget.expand
        ? SizedBox(width: double.infinity, child: child)
        : child;
  }
}
