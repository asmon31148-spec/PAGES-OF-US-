import 'package:flutter/material.dart';
import 'models/app_theme_data.dart';
import 'models/theme_palette.dart';

/// Central hand-crafted registry of couple theme sets (plus Simple Black & White).
class ThemeRegistry {
  static const String defaultThemeId = 'none';

  // 0. DEFAULT / NO THEME (Simple Pure White & Pure Black)
  static const AppThemeData simpleBlackAndWhite = AppThemeData(
    id: 'none',
    name: 'None (Simple B&W)',
    description: 'No color theme — pure crisp white paper in Light mode and deep black in Dark mode',
    emoji: '◐',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFFFFFFF),
        Color(0xFFF7F7F8),
        Color(0xFFEFEFF2),
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.98,
      primaryText: Color(0xFF111113),
      secondaryText: Color(0xFF3F3F46),
      accentColor: Color(0xFF18181B),
      iconColor: Color(0xFF27272A),
      dividerColor: Color(0x14000000),
      canvasBackground: Color(0xFFFFFFFF),
      cardBackground: Color(0xFFF7F7F8),
      specularBorderColor: Color(0xFFE2E2E6),
      specularBorderOpacity: 0.9,
      primaryButtonBg: Color(0xFF18181B),
      secondaryButtonBg: Color(0xFFECECEF),
      badgeBg: Color(0xFFECECEF),
      badgeText: Color(0xFF18181B),
      surfaceStyle: ThemeSurfaceStyle.clean,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF0A0A0C),
        Color(0xFF121215),
        Color(0xFF19191D),
      ],
      glassTint: Color(0xFF141417),
      glassOpacity: 0.96,
      primaryText: Color(0xFFF5F5F7),
      secondaryText: Color(0xFF9898A0),
      accentColor: Color(0xFFEDEDEF),
      iconColor: Color(0xFFB4B4BE),
      dividerColor: Color(0x1FFFFFFF),
      canvasBackground: Color(0xFF09090B),
      cardBackground: Color(0xFF141417),
      specularBorderColor: Color(0xFF2B2B32),
      specularBorderOpacity: 0.75,
      primaryButtonBg: Color(0xFFEDEDEF),
      secondaryButtonBg: Color(0xFF222227),
      badgeBg: Color(0xFF222227),
      badgeText: Color(0xFFF5F5F7),
      surfaceStyle: ThemeSurfaceStyle.clean,
    ),
  );

  // 1. SET 1 — WARM LINEN (Ivory Paper & Terracotta Rose / Deep Espresso & Clay)
  static const AppThemeData warmLinen = AppThemeData(
    id: 'warm_linen',
    name: 'Warm Linen',
    description: 'Warm ivory stationery, sage badges & terracotta clay in Light and Espresso Dark mode',
    emoji: '🕊️',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFF5F2EB),
        Color(0xFFEFEAE0),
        Color(0xFFD5DDD6),
      ],
      glassTint: Color(0xFFFAF8F4),
      glassOpacity: 0.96,
      primaryText: Color(0xFF231F1C),
      secondaryText: Color(0xFF6E675F),
      accentColor: Color(0xFFA86A5E),
      iconColor: Color(0xFF5D656D),
      dividerColor: Color(0x18231F1C),
      canvasBackground: Color(0xFFF5F2EB),
      cardBackground: Color(0xFFFAF8F4),
      specularBorderColor: Color(0xFFE2DDD3),
      specularBorderOpacity: 0.9,
      primaryButtonBg: Color(0xFFC8958B),
      secondaryButtonBg: Color(0xFF7D848B),
      badgeBg: Color(0xFFD5DDD6),
      badgeText: Color(0xFF3D5245),
      surfaceStyle: ThemeSurfaceStyle.warmPaper,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF1D1A17),
        Color(0xFF26221E),
        Color(0xFF2C3D32),
      ],
      glassTint: Color(0xFF26221E),
      glassOpacity: 0.95,
      primaryText: Color(0xFFF2ECE4),
      secondaryText: Color(0xFFA3998E),
      accentColor: Color(0xFFD19286),
      iconColor: Color(0xFF9FA7B0),
      dividerColor: Color(0x20F2ECE4),
      canvasBackground: Color(0xFF1D1A17),
      cardBackground: Color(0xFF26221E),
      specularBorderColor: Color(0xFF3B342E),
      specularBorderOpacity: 0.85,
      primaryButtonBg: Color(0xFF8C564D),
      secondaryButtonBg: Color(0xFF3D4249),
      badgeBg: Color(0xFF2C3D32),
      badgeText: Color(0xFFA8C9B2),
      surfaceStyle: ThemeSurfaceStyle.warmPaper,
    ),
  );

  // 2. SET 2 — EMBROIDERED GARDEN (Stitched Woven Linen & Botanical Blossoms)
  static const AppThemeData embroideredGarden = AppThemeData(
    id: 'embroidered_garden',
    name: 'Embroidered Garden',
    description: 'Tactile woven linen, hand-stitched borders & delicate botanical embroidery',
    emoji: '🪡',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFECE6DA),
        Color(0xFFC9D8E6),
        Color(0xFFE5C6C7),
      ],
      glassTint: Color(0xFFF5F0E6),
      glassOpacity: 0.96,
      primaryText: Color(0xFF26211D),
      secondaryText: Color(0xFF6C6258),
      accentColor: Color(0xFF5D7D99),
      iconColor: Color(0xFF9D6B71),
      dividerColor: Color(0x208C7B6E),
      canvasBackground: Color(0xFFECE6DA),
      cardBackground: Color(0xFFF5F0E6),
      specularBorderColor: Color(0xFFB99E93),
      specularBorderOpacity: 0.85,
      primaryButtonBg: Color(0xFFC9D8E6),
      secondaryButtonBg: Color(0xFFE5C6C7),
      badgeBg: Color(0xFFC8D6C3),
      badgeText: Color(0xFF3B4F38),
      stitchColor: Color(0xFFB99E93),
      surfaceStyle: ThemeSurfaceStyle.stitchedLinen,
      useSerifHeadings: true,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF29242B),
        Color(0xFF5C758C),
        Color(0xFF8C5E66),
      ],
      glassTint: Color(0xFF363038),
      glassOpacity: 0.95,
      primaryText: Color(0xFFF4EEE6),
      secondaryText: Color(0xFFB3A9B5),
      accentColor: Color(0xFF8BA9C4),
      iconColor: Color(0xFFC99AA2),
      dividerColor: Color(0x26E0D6E4),
      canvasBackground: Color(0xFF29242B),
      cardBackground: Color(0xFF363038),
      specularBorderColor: Color(0xFF7D7180),
      specularBorderOpacity: 0.85,
      primaryButtonBg: Color(0xFF5C758C),
      secondaryButtonBg: Color(0xFF8C5E66),
      badgeBg: Color(0xFF3B4540),
      badgeText: Color(0xFFB9D1B4),
      stitchColor: Color(0xFF7D7180),
      surfaceStyle: ThemeSurfaceStyle.stitchedLinen,
      useSerifHeadings: true,
    ),
  );

  /// All available theme sets in order (Simple B&W first, then curated sets)
  static const List<AppThemeData> allThemes = [
    simpleBlackAndWhite,
    warmLinen,
    embroideredGarden,
  ];

  /// Safe lookup by ID with fallback to Simple B&W
  static AppThemeData getById(String? id) {
    if (id == null || id.isEmpty) return simpleBlackAndWhite;
    return allThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => simpleBlackAndWhite,
    );
  }
}
