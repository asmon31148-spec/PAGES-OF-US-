import 'package:flutter/material.dart';

/// Immutable color palette defining a theme's appearance in a specific brightness mode.
class ThemePalette {
  final List<Color> gradientColors;
  final Color glassTint;
  final double glassOpacity;
  final Color primaryText;
  final Color secondaryText;
  final Color accentColor;
  final Color iconColor;
  final Color dividerColor;
  final Color canvasBackground;
  final Color cardBackground;
  final Color specularBorderColor;
  final double specularBorderOpacity;

  const ThemePalette({
    required this.gradientColors,
    required this.glassTint,
    required this.glassOpacity,
    required this.primaryText,
    required this.secondaryText,
    required this.accentColor,
    required this.iconColor,
    required this.dividerColor,
    required this.canvasBackground,
    required this.cardBackground,
    required this.specularBorderColor,
    required this.specularBorderOpacity,
  });

  /// Clean solid elevated surface color:
  /// - Dark mode: crisp neutral obsidian-slate so the screen never turns one heavy color.
  /// - Light mode: soft glare-free warm porcelain/ivory lifted off the muted paper canvas.
  Color flatSurfaceColor(bool isDark) {
    if (isDark) {
      return Color.alphaBlend(
        cardBackground.withValues(alpha: 0.28),
        const Color(0xFF15171F),
      );
    }
    final porcelain = const Color(0xFFFFFCF9);
    final base = Color.alphaBlend(
      canvasBackground.withValues(alpha: 0.14),
      porcelain,
    );
    return Color.alphaBlend(
      cardBackground.withValues(alpha: 0.35),
      base,
    );
  }

  /// Clean 1px neutral hairline border color that never clashes or overlaps card surfaces.
  Color crispBorderColor(bool isDark) => isDark
      ? Colors.white.withValues(alpha: 0.12)
      : Colors.black.withValues(alpha: 0.08);

  /// Contrast-safe foreground text/icon color on top of [accentColor].
  Color get onAccentText => contrastTextOn(accentColor);

  /// Complementary secondary accent color (distinct from [accentColor]) for icons & secondary pills.
  Color get secondaryAccent => iconColor;

  /// Subtle neutral fill for pills, chips, and icon containers in either mode.
  Color subtleFillColor(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05);

  /// Muted track/stem/divider color that stays visible in both Light & Dark mode.
  Color mutedTrackColor(bool isDark) =>
      isDark ? Colors.white.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.10);

  /// Compute readable text/icon color on any arbitrary background color.
  static Color contrastTextOn(Color bg) =>
      ThemeData.estimateBrightnessForColor(bg) == Brightness.dark
          ? Colors.white
          : const Color(0xFF1A1C22);

  /// Returns an eye-comfort tuned copy of this palette:
  /// - Light mode: warms stark white cards/canvas into soft cream paper and tones down glare.
  /// - Dark mode: warms stark white text into soft alabaster and eases harsh OLED contrast.
  ThemePalette withEyeComfort(bool isDark) {
    final warmTint = isDark ? const Color(0xFFF5DFC0) : const Color(0xFFF3DEC0);
    final warmNight = const Color(0xFF1C1917);
    return ThemePalette(
      gradientColors: gradientColors,
      glassTint: Color.alphaBlend(warmTint.withValues(alpha: isDark ? 0.05 : 0.12), glassTint),
      glassOpacity: glassOpacity,
      primaryText: isDark
          ? Color.alphaBlend(warmTint.withValues(alpha: 0.12), primaryText)
          : Color.alphaBlend(const Color(0xFF3E3226).withValues(alpha: 0.10), primaryText),
      secondaryText: isDark
          ? Color.alphaBlend(warmTint.withValues(alpha: 0.10), secondaryText)
          : Color.alphaBlend(const Color(0xFF4A3F35).withValues(alpha: 0.08), secondaryText),
      accentColor: isDark
          ? Color.alphaBlend(warmTint.withValues(alpha: 0.10), accentColor)
          : accentColor,
      iconColor: isDark
          ? Color.alphaBlend(warmTint.withValues(alpha: 0.10), iconColor)
          : iconColor,
      dividerColor: dividerColor,
      canvasBackground: isDark
          ? Color.alphaBlend(warmNight.withValues(alpha: 0.22), canvasBackground)
          : Color.alphaBlend(warmTint.withValues(alpha: 0.18), canvasBackground),
      cardBackground: isDark
          ? Color.alphaBlend(warmNight.withValues(alpha: 0.18), cardBackground)
          : Color.alphaBlend(warmTint.withValues(alpha: 0.14), cardBackground),
      specularBorderColor: specularBorderColor,
      specularBorderOpacity: specularBorderOpacity * 0.85,
    );
  }
}
