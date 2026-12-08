import 'package:flutter/material.dart';
import 'models/app_theme_data.dart';
import 'models/theme_palette.dart';

/// Central hand-crafted registry of living couple themes
class ThemeRegistry {
  static const String defaultThemeId = 'sunset_chai';

  // 1. DEFAULT SANCTUARY (The Current Obsidian Midnight / Warm Cream Silk)
  static const AppThemeData defaultSanctuary = AppThemeData(
    id: 'default_sanctuary',
    name: 'Sanctuary Obsidian',
    description: 'Deep midnight obsidian with warm terracotta, rose-plum & golden amber blooms',
    emoji: '✨',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFE07A5F), // Terracotta
        Color(0xFF7E5A9B), // Twilight Plum
        Color(0xFF3D7A6E), // Botanical Sage
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.88,
      primaryText: Color(0xFF1A1C22),
      secondaryText: Color(0xFF555D6E),
      accentColor: Color(0xFFC2563C),
      iconColor: Color(0xFF7E3AF2),
      dividerColor: Color(0x1F000000),
      canvasBackground: Color(0xFFF3E4D7),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.60,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF6B3D32), // Warm Terracotta Dusk
        Color(0xFF3B2E4E), // Twilight Plum
        Color(0xFF25443C), // Deep Botanical Sage
      ],
      glassTint: Color(0xFF1E222E),
      glassOpacity: 0.90,
      primaryText: Color(0xFFFBFBFC),
      secondaryText: Color(0xFFB4BAC8),
      accentColor: Color(0xFFF3A68F),
      iconColor: Color(0xFF9CE0B8),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 2. SUNSET CHAI (Editorial Warm Cream & Rosewine / Deep Espresso & Blush)
  static const AppThemeData sunsetChai = AppThemeData(
    id: 'sunset_chai',
    name: 'Sunset Chai',
    description: 'Warm alabaster cream, editorial rosewine & eye-comforting espresso dusk',
    emoji: '☕',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFB8546C), // Editorial Rosewine
        Color(0xFFD99B66), // Spiced Chai Amber
        Color(0xFF5D7A6C), // Cardamom Sage
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.94,
      primaryText: Color(0xFF1E171A),
      secondaryText: Color(0xFF6B5D63),
      accentColor: Color(0xFF8A3046),
      iconColor: Color(0xFFB4692E),
      dividerColor: Color(0x1C3B242B),
      canvasBackground: Color(0xFFF4E1D9),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.70,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF6B3646), // Velvet Rosewine
        Color(0xFF2D3944), // Evening Slate
        Color(0xFF2A463B), // Cardamom Forest
      ],
      glassTint: Color(0xFF221D28),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFAF5F2),
      secondaryText: Color(0xFFBDB0B8),
      accentColor: Color(0xFFF4B6C2),
      iconColor: Color(0xFFF3C68F),
      dividerColor: Color(0x22FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.30,
    ),
  );

  // 3. MIDNIGHT RAIN (Deep Slate, Indigo, Electric Cyan)
  static const AppThemeData midnightRain = AppThemeData(
    id: 'midnight_rain',
    name: 'Midnight Rain',
    description: 'Quiet nighttime showers, neon puddles and electric blue moonlight',
    emoji: '🌧️',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF38BDF8), // Sky Rain
        Color(0xFF818CF8), // Soft Indigo
        Color(0xFF2DD4BF), // Dew Teal
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF0F172A),
      secondaryText: Color(0xFF475569),
      accentColor: Color(0xFF0369A1),
      iconColor: Color(0xFF4F46E5),
      dividerColor: Color(0x1F0F172A),
      canvasBackground: Color(0xFFDCE7F6),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF23436B), // Rain Slate Blue
        Color(0xFF3E2D5C), // Midnight Violet
        Color(0xFF1D4846), // Deep Pine Teal
      ],
      glassTint: Color(0xFF0B132B),
      glassOpacity: 0.92,
      primaryText: Color(0xFFF8FAFC),
      secondaryText: Color(0xFF94A3B8),
      accentColor: Color(0xFF93C5FD),
      iconColor: Color(0xFFFDE68A),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 4. LAVENDER DREAM (Velvet Plum, Soft Lilac, Alabaster)
  static const AppThemeData lavenderDream = AppThemeData(
    id: 'lavender_dream',
    name: 'Lavender Dream',
    description: 'Soft purple haze, gentle twilight petals and dreamy velvet lavender',
    emoji: '💜',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFC084FC), // Lavender
        Color(0xFFF472B6), // Soft Orchid
        Color(0xFF5EEAD4), // Botanical Mint
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF1E102E),
      secondaryText: Color(0xFF5B4A6F),
      accentColor: Color(0xFF9333EA),
      iconColor: Color(0xFFBE185D),
      dividerColor: Color(0x1F3B0764),
      canvasBackground: Color(0xFFE9DDF6),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF4C326E), // Twilight Lavender
        Color(0xFF6B324E), // Dusty Orchid
        Color(0xFF244544), // Sage Teal
      ],
      glassTint: Color(0xFF140D1E),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFAF5FF),
      secondaryText: Color(0xFFA899B8),
      accentColor: Color(0xFFD8B4FE),
      iconColor: Color(0xFF86EFAC),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 5. SKY AND MINT (Airy Sky Blue, Crisp Seafoam Mint, Soft Cloud)
  static const AppThemeData skyAndMint = AppThemeData(
    id: 'sky_and_mint',
    name: 'Sky & Mint',
    description: 'Crisp morning air, cool sea breezes and fresh green mint leaves',
    emoji: '🌱',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF38BDF8), // Clear Sky
        Color(0xFF34D399), // Fresh Mint
        Color(0xFF67E8F9), // Lagoon
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF0F241F),
      secondaryText: Color(0xFF436058),
      accentColor: Color(0xFF047857),
      iconColor: Color(0xFF0284C7),
      dividerColor: Color(0x1F064E3B),
      canvasBackground: Color(0xFFD8EFE8),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF1E4C3E), // Deep Forest Mint
        Color(0xFF263B59), // Twilight Sky Slate
        Color(0xFF56394A), // Warm Dusk Rose
      ],
      glassTint: Color(0xFF0A1814),
      glassOpacity: 0.92,
      primaryText: Color(0xFFF0FDF4),
      secondaryText: Color(0xFF98B2A6),
      accentColor: Color(0xFF6EE7B7),
      iconColor: Color(0xFF93C5FD),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 6. ROSE QUARTZ (Blush Pink, Champagne Glow, Ethereal Cream)
  static const AppThemeData roseQuartz = AppThemeData(
    id: 'rose_quartz',
    name: 'Rose Quartz',
    description: 'Delicate mineral crystal blush, warm champagne and tender romantic intimacy',
    emoji: '🌸',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFFB7185), // Soft Rose
        Color(0xFFF472B6), // Blush
        Color(0xFFFBBF24), // Champagne Gold
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF281119),
      secondaryText: Color(0xFF6E4D5A),
      accentColor: Color(0xFFE11D48),
      iconColor: Color(0xFFB45309),
      dividerColor: Color(0x22881337),
      canvasBackground: Color(0xFFF7DCE3),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF6B3246), // Deep Velvet Rose
        Color(0xFF2D3948), // Twilight Slate
        Color(0xFF3A472B), // Sage Olive
      ],
      glassTint: Color(0xFF1E0E14),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFFF1F2),
      secondaryText: Color(0xFFBFA0AA),
      accentColor: Color(0xFFFDA4AF),
      iconColor: Color(0xFFFDE68A),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 7. OCEAN GLOW (Deep Marine, Bioluminescent Teal, Cyan Pearl)
  static const AppThemeData oceanGlow = AppThemeData(
    id: 'ocean_glow',
    name: 'Ocean Glow',
    description: 'Bioluminescent deep seas, glowing coral reef reflections and tranquil waters',
    emoji: '🌊',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF06B6D4), // Cyan
        Color(0xFF0EA5E9), // Marine
        Color(0xFF14B8A6), // Aqua
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF08252C),
      secondaryText: Color(0xFF385E67),
      accentColor: Color(0xFF0E7490),
      iconColor: Color(0xFFE11D48),
      dividerColor: Color(0x1F164E63),
      canvasBackground: Color(0xFFD9EDF2),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF1B4C5E), // Deep Marine Teal
        Color(0xFF4D314B), // Coral Dusk Plum
        Color(0xFF1F473A), // Sea Kelp Forest
      ],
      glassTint: Color(0xFF08171E),
      glassOpacity: 0.92,
      primaryText: Color(0xFFECFEFF),
      secondaryText: Color(0xFF8BB5BF),
      accentColor: Color(0xFF67E8F9),
      iconColor: Color(0xFFFDA4AF),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 8. GOLDEN HOUR (Warm Honey Amber, Apricot Nectar, Sunset Gold)
  static const AppThemeData goldenHour = AppThemeData(
    id: 'golden_hour',
    name: 'Golden Hour',
    description: 'Sun-drenched late afternoons, rich wildflower honey and gleaming golden rays',
    emoji: '🌅',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFF59E0B), // Golden Amber
        Color(0xFFFB923C), // Sun Apricot
        Color(0xFFFCD34D), // Sunburst
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF271705),
      secondaryText: Color(0xFF6A543C),
      accentColor: Color(0xFFB45309),
      iconColor: Color(0xFFC2410C),
      dividerColor: Color(0x2278350F),
      canvasBackground: Color(0xFFF6E6D2),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF6A4824), // Warm Honey Amber
        Color(0xFF2D394A), // Twilight Slate
        Color(0xFF39462B), // Golden Olive Sage
      ],
      glassTint: Color(0xFF1B1206),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFFFBEB),
      secondaryText: Color(0xFFBEA88B),
      accentColor: Color(0xFFFCD34D),
      iconColor: Color(0xFFFDBA74),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 9. CHERRY BLOSSOM (Sakura Pink, Soft Strawberry, Cream Silk)
  static const AppThemeData cherryBlossom = AppThemeData(
    id: 'cherry_blossom',
    name: 'Cherry Blossom',
    description: 'Dancing spring petals, sweet strawberry cream and gentle Tokyo breezes',
    emoji: '🌸',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFF472B6), // Sakura Blossom
        Color(0xFFFDA4AF), // Petal Pink
        Color(0xFF6EE7B7), // Spring Leaf Mint
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF2B101D),
      secondaryText: Color(0xFF704A5D),
      accentColor: Color(0xFFDB2777),
      iconColor: Color(0xFF0D9488),
      dividerColor: Color(0x1F831843),
      canvasBackground: Color(0xFFF6DAE7),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF7A3B54), // Dusty Sakura Rose
        Color(0xFF2D3846), // Twilight Slate
        Color(0xFF28463B), // Sage Forest
      ],
      glassTint: Color(0xFF1B0B14),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFDF2F8),
      secondaryText: Color(0xFFBFA0B0),
      accentColor: Color(0xFFF8BBD0),
      iconColor: Color(0xFF86EFAC),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 10. NORTHERN LIGHTS (Aurora Emerald, Deep Polar Night, Electric Violet)
  static const AppThemeData northernLights = AppThemeData(
    id: 'northern_lights',
    name: 'Northern Lights',
    description: 'Shimmering Arctic aurora, dancing emerald ribbons and celestial polar mystery',
    emoji: '🌌',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF10B981), // Aurora Emerald
        Color(0xFF06B6D4), // Cyan Glow
        Color(0xFF8B5CF6), // Sky Violet
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF09231D),
      secondaryText: Color(0xFF3F6359),
      accentColor: Color(0xFF047857),
      iconColor: Color(0xFF0284C7),
      dividerColor: Color(0x1F064E3B),
      canvasBackground: Color(0xFFD9EFEA),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF1B4B3E), // Aurora Emerald
        Color(0xFF23395B), // Polar Night Blue
        Color(0xFF4B2F6E), // Celestial Violet
      ],
      glassTint: Color(0xFF071714),
      glassOpacity: 0.92,
      primaryText: Color(0xFFECFDF5),
      secondaryText: Color(0xFF8CBAB0),
      accentColor: Color(0xFF6EE7B7),
      iconColor: Color(0xFFC4B5FD),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 11. PEACH FIZZ (Juicy Peach, Coral Fizz, Morning Sun)
  static const AppThemeData peachFizz = AppThemeData(
    id: 'peach_fizz',
    name: 'Peach Fizz',
    description: 'Sparkling peach bellinis, cheerful citrus sunrise and sweet summer mornings',
    emoji: '🍑',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFFB923C), // Juicy Peach
        Color(0xFFF472B6), // Coral Pink
        Color(0xFFFBBF24), // Sun Fizz
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF28160B),
      secondaryText: Color(0xFF6B5140),
      accentColor: Color(0xFFC2410C),
      iconColor: Color(0xFFBE185D),
      dividerColor: Color(0x227C2D12),
      canvasBackground: Color(0xFFF7E2D2),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF6E3B28), // Spiced Peach Dusk
        Color(0xFF5D2D46), // Velvet Coral Plum
        Color(0xFF2D453B), // Citrus Leaf Sage
      ],
      glassTint: Color(0xFF1A1009),
      glassOpacity: 0.92,
      primaryText: Color(0xFFFFF7ED),
      secondaryText: Color(0xFFBEA595),
      accentColor: Color(0xFFFDBA74),
      iconColor: Color(0xFFF9A8D4),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 12. MOONLIT BLUE (Midnight Sapphire, Powder Blue, Silver Moonbeam)
  static const AppThemeData moonlitBlue = AppThemeData(
    id: 'moonlit_blue',
    name: 'Moonlit Blue',
    description: 'Silver moonlight on still lakes, sapphire shadows and deep peaceful serenity',
    emoji: '🌙',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF60A5FA), // Powder Sky
        Color(0xFF818CF8), // Periwinkle
        Color(0xFF93C5FD), // Silver Mist
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF0F1A2C),
      secondaryText: Color(0xFF4A5C75),
      accentColor: Color(0xFF2563EB),
      iconColor: Color(0xFFB45309),
      dividerColor: Color(0x1F1E3A8A),
      canvasBackground: Color(0xFFDCE6F7),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF213C6B), // Midnight Sapphire
        Color(0xFF3E2B5C), // Twilight Indigo
        Color(0xFF1F4745), // Moonlit Pine
      ],
      glassTint: Color(0xFF0A1124),
      glassOpacity: 0.92,
      primaryText: Color(0xFFEFF6FF),
      secondaryText: Color(0xFF95A8C4),
      accentColor: Color(0xFF93C5FD),
      iconColor: Color(0xFFFDE68A),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.38,
    ),
  );

  // 13. FOREST MIST (Dewy Pine, Sage Spruce, Morning Fog)
  static const AppThemeData forestMist = AppThemeData(
    id: 'forest_mist',
    name: 'Forest Mist',
    description: 'Ancient pine woods at dawn, soft rolling morning fog and deep herbal quietude',
    emoji: '🌲',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFF4ADE80), // Spring Pine
        Color(0xFF2DD4BF), // Dew Emerald
        Color(0xFFA3E635), // Soft Moss
      ],
      glassTint: Color(0xFFFFFFFF),
      glassOpacity: 0.90,
      primaryText: Color(0xFF132415),
      secondaryText: Color(0xFF475E4A),
      accentColor: Color(0xFF15803D),
      iconColor: Color(0xFFA16207),
      dividerColor: Color(0x1F14532D),
      canvasBackground: Color(0xFFDBEEDF),
      cardBackground: Color(0xFFFFFFFF),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.65,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF214A31), // Deep Evergreen
        Color(0xFF2B384A), // Misty Slate
        Color(0xFF563B43), // Woodland Rose
      ],
      glassTint: Color(0xFF0C190F),
      glassOpacity: 0.92,
      primaryText: Color(0xFFF0FDF4),
      secondaryText: Color(0xFF97B29B),
      accentColor: Color(0xFF86EFAC),
      iconColor: Color(0xFFFDE68A),
      dividerColor: Color(0x28FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.35,
    ),
  );

  // 14. VELVET NOIR (Soft Dark Romance: Matte Dusk Rose in Dark Mode / Soft Rose Silk in Light Mode)
  static const AppThemeData velvetNoir = AppThemeData(
    id: 'velvet_noir',
    name: 'Velvet Noir',
    description: 'Soft matte dusk rosewood in dark mode, calm blush silk in light mode — zero eye strain',
    emoji: '🥀',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFF6E0E8), // Soft Dusty Rose Mist
        Color(0xFFF9E5E9), // Warm Blush Linen
        Color(0xFFF1E2F4), // Gentle Orchid Milk
      ],
      glassTint: Color(0xFFFFFBFB),
      glassOpacity: 0.94,
      primaryText: Color(0xFF332229),
      secondaryText: Color(0xFF7A5D68),
      accentColor: Color(0xFF9A4B5E),
      iconColor: Color(0xFF9A6B2F),
      dividerColor: Color(0x18B46578),
      canvasBackground: Color(0xFFF4DFE6),
      cardBackground: Color(0xFFFFFAFA),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.72,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF5C3140), // Soft Velvet Rosewood
        Color(0xFF2C3442), // Smoked Slate
        Color(0xFF2B4239), // Dusk Moss
      ],
      glassTint: Color(0xFF241A1F),
      glassOpacity: 0.94,
      primaryText: Color(0xFFF2E4E9),
      secondaryText: Color(0xFFB59BA4),
      accentColor: Color(0xFFE8B4C2),
      iconColor: Color(0xFFE9C97A),
      dividerColor: Color(0x1ED08698),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFD08698),
      specularBorderOpacity: 0.18,
    ),
  );

  // 15. CASHMERE OAT (Eye-Comfort Soft Aesthetic: Warm Oat Milk & Chamomile Blush)
  static const AppThemeData cashmereOat = AppThemeData(
    id: 'cashmere_oat',
    name: 'Cashmere Oat',
    description: 'Ultra-gentle warm oat milk, soft chamomile cream & muted rosewood for pure eye comfort',
    emoji: '🕊️',
    lightPalette: ThemePalette(
      gradientColors: [
        Color(0xFFF3E5D8), // Warm Oat Milk
        Color(0xFFEAD7C9), // Cashmere Cream
        Color(0xFFE3DFD4), // Soft Chamomile Linen
      ],
      glassTint: Color(0xFFFFFBF6),
      glassOpacity: 0.95,
      primaryText: Color(0xFF2B241E),
      secondaryText: Color(0xFF6B5D52),
      accentColor: Color(0xFF945840),
      iconColor: Color(0xFF4D655A),
      dividerColor: Color(0x186B5D52),
      canvasBackground: Color(0xFFF1E4D6),
      cardBackground: Color(0xFFFFFCF7),
      specularBorderColor: Color(0xFFFFFFFF),
      specularBorderOpacity: 0.75,
    ),
    darkPalette: ThemePalette(
      gradientColors: [
        Color(0xFF563D2F), // Roasted Cocoa
        Color(0xFF2D3842), // Evening Slate
        Color(0xFF2B4236), // Chamomile Sage
      ],
      glassTint: Color(0xFF1A1512),
      glassOpacity: 0.94,
      primaryText: Color(0xFFF5ECE3),
      secondaryText: Color(0xFFB5A495),
      accentColor: Color(0xFFE6B89C),
      iconColor: Color(0xFFA3C9B3),
      dividerColor: Color(0x22FFFFFF),
      canvasBackground: Color(0xFF101218),
      cardBackground: Color(0xFF171922),
      specularBorderColor: Color(0xFFD49A7A),
      specularBorderOpacity: 0.28,
    ),
  );

  /// All 15 living couple themes in order
  static const List<AppThemeData> allThemes = [
    defaultSanctuary,
    sunsetChai,
    cashmereOat,
    velvetNoir,
    midnightRain,
    lavenderDream,
    skyAndMint,
    roseQuartz,
    oceanGlow,
    goldenHour,
    cherryBlossom,
    northernLights,
    peachFizz,
    moonlitBlue,
    forestMist,
  ];

  /// Safe lookup by ID with fallback to Sunset Chai
  static AppThemeData getById(String? id) {
    if (id == null || id.isEmpty) return sunsetChai;
    return allThemes.firstWhere(
      (t) => t.id == id,
      orElse: () => sunsetChai,
    );
  }
}
