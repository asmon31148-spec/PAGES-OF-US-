import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/models/theme_palette.dart';
import '../providers/theme_provider.dart';

/// Shared editorial magazine-style section header used across main tabs & sub-screens.
class EditorialHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String? subtitle;
  final EdgeInsetsGeometry padding;
  final double titleSize;

  const EditorialHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    this.subtitle,
    this.padding = const EdgeInsets.fromLTRB(20, 6, 20, 14),
    this.titleSize = 30,
  });

  @override
  Widget build(BuildContext context) {
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (eyebrow.trim().isNotEmpty && !eyebrow.trim().startsWith('0')) ...[
            Text(
              eyebrow.toUpperCase(),
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.9,
                color: palette.accentColor,
              ),
            ),
            const SizedBox(height: 5),
          ],
          Text(
            title,
            style: TextStyle(
              fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
              fontSize: titleSize,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              height: 1.08,
              color: palette.primaryText,
            ),
          ),
          if (subtitle != null && subtitle!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.38,
                color: palette.secondaryText,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
