import 'package:flutter/material.dart';

/// Visual surface finish for a living theme set.
enum ThemeSurfaceStyle {
  /// Pure flat crisp paper / obsidian (used by Simple B&W)
  clean,

  /// Warm editorial stationery paper (Set 1 · Warm Linen)
  warmPaper,

  /// Tactile woven linen with stitched thread borders & corner botanical embroidery (Set 2)
  stitchedLinen,

  /// Layered craft paper with mountain/leaf line-art & folder-tab depth (Set 3)
  scrapbook,

  /// Pastel blush / midnight plum with twinkling hearts/stars & dashed rose frames (Set 4)
  kawaiiBlush,

  /// Dreamy starlit sky & layered clouds (Set 5)
  starlitSky,
}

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

  /// Optional semantic tokens for rich multi-element theme sets
  final Color? primaryButtonBg;
  final Color? secondaryButtonBg;
  final Color? badgeBg;
  final Color? badgeText;
  final Color? stitchColor;
  final ThemeSurfaceStyle surfaceStyle;
  final bool useSerifHeadings;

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
    this.primaryButtonBg,
    this.secondaryButtonBg,
    this.badgeBg,
    this.badgeText,
    this.stitchColor,
    this.surfaceStyle = ThemeSurfaceStyle.warmPaper,
    this.useSerifHeadings = false,
  });

  bool get useStitchedBorder =>
      surfaceStyle == ThemeSurfaceStyle.stitchedLinen ||
      surfaceStyle == ThemeSurfaceStyle.kawaiiBlush;

  /// Effective primary CTA fill color.
  Color get resolvedPrimaryButtonBg => primaryButtonBg ?? accentColor;

  /// Effective secondary CTA fill color.
  Color resolvedSecondaryButtonBg(bool isDark) =>
      secondaryButtonBg ?? flatSurfaceColor(isDark);

  /// Effective status badge pill background.
  Color resolvedBadgeBg(bool isDark) =>
      badgeBg ??
      (isDark
          ? accentColor.withValues(alpha: 0.18)
          : accentColor.withValues(alpha: 0.12));

  /// Effective status badge pill text.
  Color get resolvedBadgeText => badgeText ?? accentColor;

  /// Clean solid elevated surface color:
  /// - In `clean` / `stitchedLinen` / `warmPaper` sets, uses the curated [cardBackground] directly
  ///   so Light and Dark mode match the exact theme set palette.
  Color flatSurfaceColor(bool isDark) {
    if (surfaceStyle == ThemeSurfaceStyle.clean ||
        surfaceStyle == ThemeSurfaceStyle.stitchedLinen ||
        surfaceStyle == ThemeSurfaceStyle.scrapbook ||
        surfaceStyle == ThemeSurfaceStyle.kawaiiBlush ||
        surfaceStyle == ThemeSurfaceStyle.starlitSky) {
      return cardBackground;
    }
    return isDark
        ? Color.alphaBlend(
            cardBackground.withValues(alpha: 0.72),
            const Color(0xFF1A1714),
          )
        : cardBackground;
  }

  /// Clean 1px border color (or thread-stitch tone for stitchedLinen).
  Color crispBorderColor(bool isDark) => stitchColor ??
      (isDark
          ? Colors.white.withValues(alpha: 0.12)
          : Colors.black.withValues(alpha: 0.09));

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
      primaryButtonBg: primaryButtonBg,
      secondaryButtonBg: secondaryButtonBg,
      badgeBg: badgeBg,
      badgeText: badgeText,
      stitchColor: stitchColor,
      surfaceStyle: surfaceStyle,
      useSerifHeadings: useSerifHeadings,
    );
  }
}
