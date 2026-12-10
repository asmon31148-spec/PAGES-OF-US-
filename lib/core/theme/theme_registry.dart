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
        Color(0xFFCFA395), // Soft Terracotta Clay
        Color(0xFFA395B5), // Dusty Plum
        Color(0xFF8AA89E), // Botanical Sage
      ],
      glassTint: Color(0xFFFFFCF9),
      glassOpacity: 0.94,
      primaryText: Color(0xFF221D1A),
      secondaryText: Color(0xFF635A54),
      accentColor: Color(0xFF9E4E3D),
      iconColor: Color(0xFF664F7D),
      dividerColor: Color(0x18000000),
      canvasBackground: Color(0xFFF5F1EC),
      cardBackground: Color(0xFFFCF9F5),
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
        Color(0xFFC9979F), // Editorial Dusty Rosewine
        Color(0xFFD9B696), // Spiced Chai Amber
        Color(0xFF8AA699), // Cardamom Sage
      ],
      glassTint: Color(0xFFFFFCF9),
      glassOpacity: 0.95,
      primaryText: Color(0xFF221A17),
      secondaryText: Color(0xFF6B5D57),
      accentColor: Color(0xFF8C4352),
      iconColor: Color(0xFF9E633A),
      dividerColor: Color(0x183B242B),
      canvasBackground: Color(0xFFF5EFEA),
      cardBackground: Color(0xFFFCF9F6),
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
        Color(0xFF92B7D9), // Muted Sky Rain
        Color(0xFFA2ADD6), // Soft Indigo
        Color(0xFF85BEB8), // Dew Teal
      ],
      glassTint: Color(0xFFFCFDFF),
      glassOpacity: 0.94,
      primaryText: Color(0xFF18202C),
      secondaryText: Color(0xFF525F73),
      accentColor: Color(0xFF2D5D8A),
      iconColor: Color(0xFF55539E),
      dividerColor: Color(0x180F172A),
      canvasBackground: Color(0xFFF1F4F7),
      cardBackground: Color(0xFFFAFBFD),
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
        Color(0xFFBAAAD4), // Dusty Iris
        Color(0xFFD1AEC2), // Soft Orchid
        Color(0xFF93BDB6), // Botanical Mint
      ],
      glassTint: Color(0xFFFCFBFE),
      glassOpacity: 0.94,
      primaryText: Color(0xFF211B2B),
      secondaryText: Color(0xFF615770),
      accentColor: Color(0xFF6B4C96),
      iconColor: Color(0xFF994D69),
      dividerColor: Color(0x183B0764),
      canvasBackground: Color(0xFFF3F1F6),
      cardBackground: Color(0xFFFAF9FC),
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
        Color(0xFF92C0D4), // Clear Mist Sky
        Color(0xFF92C7B4), // Eucalyptus Mint
        Color(0xFFA2D1D9), // Pale Lagoon
      ],
      glassTint: Color(0xFFFBFEFD),
      glassOpacity: 0.94,
      primaryText: Color(0xFF162623),
      secondaryText: Color(0xFF506963),
      accentColor: Color(0xFF286E5A),
      iconColor: Color(0xFF2F698C),
      dividerColor: Color(0x18064E3B),
      canvasBackground: Color(0xFFF1F6F4),
      cardBackground: Color(0xFFFAFDFC),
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
        Color(0xFFD6A4AE), // Muted Mineral Rose
        Color(0xFFE2C1BC), // Pale Pearl Blush
        Color(0xFFCBB182), // Champagne Wheat
      ],
      glassTint: Color(0xFFFFFCFC),
      glassOpacity: 0.94,
      primaryText: Color(0xFF261B1E),
      secondaryText: Color(0xFF6B5B60),
      accentColor: Color(0xFF994A5A),
      iconColor: Color(0xFF916736),
      dividerColor: Color(0x18881337),
      canvasBackground: Color(0xFFF6F1F1),
      cardBackground: Color(0xFFFCFAFA),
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
        Color(0xFF8EBCC7), // Soft Sea Glass
        Color(0xFF94B5D1), // Misty Marine
        Color(0xFF88BEB8), // Tranquil Aqua
      ],
      glassTint: Color(0xFFFBFEFE),
      glassOpacity: 0.94,
      primaryText: Color(0xFF16262B),
      secondaryText: Color(0xFF4E666E),
      accentColor: Color(0xFF25697A),
      iconColor: Color(0xFF994A5A),
      dividerColor: Color(0x18164E63),
      canvasBackground: Color(0xFFF1F5F6),
      cardBackground: Color(0xFFFAFDFD),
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
        Color(0xFFD9B684), // Honey Parchment
        Color(0xFFD9A78B), // Warm Apricot
        Color(0xFFCCC089), // Meadow Oat
      ],
      glassTint: Color(0xFFFFFDFA),
      glassOpacity: 0.94,
      primaryText: Color(0xFF2B2014),
      secondaryText: Color(0xFF6E5E4B),
      accentColor: Color(0xFF965B24),
      iconColor: Color(0xFF994D34),
      dividerColor: Color(0x1878350F),
      canvasBackground: Color(0xFFF6F2EB),
      cardBackground: Color(0xFFFCF9F3),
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
        Color(0xFFD8A7B8), // Dusty Sakura Silk
        Color(0xFFE3C4CB), // Pale Petal Cream
        Color(0xFF9AC2B5), // Soft Leaf Sage
      ],
      glassTint: Color(0xFFFFFCFD),
      glassOpacity: 0.94,
      primaryText: Color(0xFF261C20),
      secondaryText: Color(0xFF6B5B62),
      accentColor: Color(0xFF9C4B68),
      iconColor: Color(0xFF2F6E64),
      dividerColor: Color(0x18831843),
      canvasBackground: Color(0xFFF5F0F2),
      cardBackground: Color(0xFFFCF9FA),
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
        Color(0xFF88BFAD), // Soft Pine Aurora
        Color(0xFF8BBAC7), // Glacial Mist
        Color(0xFFA79CC7), // Twilight Violet
      ],
      glassTint: Color(0xFFFBFEFD),
      glassOpacity: 0.94,
      primaryText: Color(0xFF162622),
      secondaryText: Color(0xFF4E665F),
      accentColor: Color(0xFF276B56),
      iconColor: Color(0xFF4F5E94),
      dividerColor: Color(0x18064E3B),
      canvasBackground: Color(0xFFF1F6F4),
      cardBackground: Color(0xFFFAFDFC),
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
        Color(0xFFD9B298), // Soft Baked Peach
        Color(0xFFD9A7B9), // Muted Coral Rose
        Color(0xFFD9C18E), // Morning Wheat
      ],
      glassTint: Color(0xFFFFFCF9),
      glassOpacity: 0.94,
      primaryText: Color(0xFF2B1F18),
      secondaryText: Color(0xFF6E5B4F),
      accentColor: Color(0xFF9E5339),
      iconColor: Color(0xFF944C66),
      dividerColor: Color(0x187C2D12),
      canvasBackground: Color(0xFFF6F1EC),
      cardBackground: Color(0xFFFCF9F5),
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
        Color(0xFF96B5D9), // Muted Lake Sky
        Color(0xFFA2A7D4), // Soft Periwinkle
        Color(0xFFA9C0DB), // Silver Mist
      ],
      glassTint: Color(0xFFFCFDFF),
      glassOpacity: 0.94,
      primaryText: Color(0xFF18212E),
      secondaryText: Color(0xFF525E73),
      accentColor: Color(0xFF355C96),
      iconColor: Color(0xFF8F6535),
      dividerColor: Color(0x181E3A8A),
      canvasBackground: Color(0xFFF1F4F8),
      cardBackground: Color(0xFFFAFBFD),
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
        Color(0xFF91C2A1), // Soft Pine Leaf
        Color(0xFF89B8B0), // Morning Dew Sage
        Color(0xFFAEBA87), // Warm Moss
      ],
      glassTint: Color(0xFFFCFDFB),
      glassOpacity: 0.94,
      primaryText: Color(0xFF1A261C),
      secondaryText: Color(0xFF526455),
      accentColor: Color(0xFF2D6B42),
      iconColor: Color(0xFF876333),
      dividerColor: Color(0x1814532D),
      canvasBackground: Color(0xFFF1F5F1),
      cardBackground: Color(0xFFFAFDF9),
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
        Color(0xFFC79AA6), // Soft Dusty Rose Mist
        Color(0xFFB8A5B4), // Warm Velvet Mauve
        Color(0xFF8EA398), // Muted Dusk Sage
      ],
      glassTint: Color(0xFFFFFCFC),
      glassOpacity: 0.95,
      primaryText: Color(0xFF291F23),
      secondaryText: Color(0xFF6E5D63),
      accentColor: Color(0xFF8F4C5B),
      iconColor: Color(0xFF8C6A38),
      dividerColor: Color(0x16B46578),
      canvasBackground: Color(0xFFF4EFF0),
      cardBackground: Color(0xFFFCFAFA),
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
