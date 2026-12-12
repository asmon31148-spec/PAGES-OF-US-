import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../../providers/theme_provider.dart';
import '../../theme/glass_tokens.dart';

/// Reusable Apple iOS 26 Liquid Glass Modal Bottom Sheet
class GlassSheet extends StatelessWidget {
  final Widget child;
  final String? title;
  final Widget? trailing;
  final double maxHeight;

  const GlassSheet({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.maxHeight = 0.85,
  });

  static Future<T?> show<T>(
    BuildContext context, {
    required Widget child,
    String? title,
    Widget? trailing,
    double maxHeight = 0.85,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black54,
      builder: (ctx) => GlassSheet(
        title: title,
        trailing: trailing,
        maxHeight: maxHeight,
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final sheetHeight = mediaQuery.size.height * maxHeight;
    final theme = context.watch<ThemeProvider>();
    final isDark = theme.isDark;
    final palette = theme.currentPalette;

    return Container(
      constraints: BoxConstraints(maxHeight: sheetHeight),
      decoration: BoxDecoration(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(GlassTokens.radiusSheet)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.14),
            blurRadius: 32,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(GlassTokens.radiusSheet)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: GlassTokens.blurStrong, sigmaY: GlassTokens.blurStrong),
          child: Container(
            decoration: BoxDecoration(
              color: palette.cardBackground.withValues(alpha: isDark ? 0.94 : 0.97),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(GlassTokens.radiusSheet)),
              border: Border(
                top: BorderSide(color: palette.crispBorderColor(isDark), width: 1.2),
                left: BorderSide(color: palette.crispBorderColor(isDark).withValues(alpha: 0.5), width: 1),
                right: BorderSide(color: palette.crispBorderColor(isDark).withValues(alpha: 0.5), width: 1),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Drag Handle Pill
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(top: 10, bottom: 8),
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: palette.secondaryText.withValues(alpha: 0.38),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),

                  // Optional Header Title
                  if (title != null || trailing != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                      child: Row(
                        children: [
                          if (title != null)
                            Expanded(
                              child: Text(
                                title!,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primaryText,
                                ),
                              ),
                            ),
                          if (trailing != null) trailing!,
                        ],
                      ),
                    ),
                  if (title != null || trailing != null)
                    Divider(color: palette.crispBorderColor(isDark), height: 1),

                  Flexible(child: child),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
