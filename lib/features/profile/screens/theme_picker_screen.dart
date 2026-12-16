import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/theme_registry.dart';
import '../../../core/theme/models/app_theme_data.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_background.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_card.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../widgets/editorial_ui.dart';

/// Screen allowing couples to select and customize their shared living theme.
/// Any change syncs instantly to the partner's phone in real-time.
class ThemePickerScreen extends StatelessWidget {
  const ThemePickerScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final authProvider = context.watch<AuthProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;

    final user = authProvider.user;
    final space = authProvider.space;
    final spaceId = space?.id ?? user?.spaceId ?? '';
    final userId = user?.id ?? '';
    final userName = user?.nickname ?? 'Partner';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LiquidGlassBackground(
        child: SafeArea(
          child: Column(
            children: [
              // 1. Top Navigation Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Navigator.of(context).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? Colors.white.withValues(alpha: 0.12) : Colors.black.withValues(alpha: 0.06),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Shared Living Themes',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                              color: palette.primaryText,
                            ),
                          ),
                          Text(
                            'Synchronized in real-time for both of you',
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 2. Active Theme & Partner Info Card
              _buildPartnerStatusHeader(context, themeProvider, palette, isDark),

              // 3. Brightness Mode Toggle (Light / Dark / System)
              _buildBrightnessSelector(context, themeProvider, palette, isDark, spaceId, userId, userName),

              // 4. Scrollable Content: Theme Grid + Performance Modes
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                        child: Text(
                          'COLLECTION (${ThemeRegistry.allThemes.length} THEMES)',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.1,
                            color: palette.accentColor,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),

                      // Theme Grid
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio: 0.88,
                        ),
                        itemCount: ThemeRegistry.allThemes.length,
                        itemBuilder: (context, index) {
                          final theme = ThemeRegistry.allThemes[index];
                          final isSelected = theme.id == themeProvider.themeId;

                          return _buildThemeCard(
                            context,
                            theme: theme,
                            isSelected: isSelected,
                            isDark: isDark,
                            palette: palette,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              themeProvider.updateTheme(
                                theme.id,
                                spaceId: spaceId,
                                userId: userId,
                                userName: userName,
                              );
                            },
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPartnerStatusHeader(
    BuildContext context,
    ThemeProvider themeProvider,
    ThemePalette palette,
    bool isDark,
  ) {
    final updatedByName = themeProvider.lastUpdatedByName ?? 'Partner';
    final updatedAt = themeProvider.lastUpdatedAt;
    String timeAgo = 'recently';
    if (updatedAt != null) {
      final diff = DateTime.now().toUtc().difference(updatedAt);
      if (diff.inMinutes < 1) {
        timeAgo = 'just now';
      } else if (diff.inMinutes < 60) {
        timeAgo = '${diff.inMinutes}m ago';
      } else if (diff.inHours < 24) {
        timeAgo = '${diff.inHours}h ago';
      } else {
        timeAgo = '${diff.inDays}d ago';
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: LiquidGlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        radius: 18,
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: themeProvider.currentPalette.accentColor.withValues(alpha: 0.18),
                border: Border.all(
                  color: themeProvider.currentPalette.accentColor.withValues(alpha: 0.45),
                  width: 1.0,
                ),
              ),
              child: Text(
                themeProvider.currentTheme.emoji,
                style: const TextStyle(fontSize: 16),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Active: ${themeProvider.currentTheme.name}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: palette.primaryText,
                    ),
                  ),
                  Text(
                    'Updated by $updatedByName · $timeAgo',
                    style: TextStyle(
                      fontSize: 11,
                      color: palette.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: palette.accentColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                'LIVE SYNC',
                style: TextStyle(
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: palette.accentColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBrightnessSelector(
    BuildContext context,
    ThemeProvider themeProvider,
    ThemePalette palette,
    bool isDark,
    String spaceId,
    String userId,
    String userName,
  ) {
    final modes = [
      {'id': 'light', 'label': 'Light ☀️'},
      {'id': 'dark', 'label': 'Dark 🌙'},
      {'id': 'system', 'label': 'System ⚙️'},
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.05),
      ),
      child: Row(
        children: modes.map((m) {
          final isSelected = themeProvider.brightnessMode == m['id'];
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                themeProvider.setBrightnessMode(
                  m['id']!,
                  spaceId: spaceId,
                  userId: userId,
                  userName: userName,
                );
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: isSelected
                      ? (isDark ? Colors.white.withValues(alpha: 0.16) : Colors.white)
                      : Colors.transparent,
                  border: isSelected
                      ? Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.25)
                              : Colors.black.withValues(alpha: 0.12),
                          width: 1.0,
                        )
                      : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  m['label']!,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    color: isSelected ? palette.primaryText : palette.secondaryText,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildThemeCard(
    BuildContext context, {
    required AppThemeData theme,
    required bool isSelected,
    required bool isDark,
    required ThemePalette palette,
    required VoidCallback onTap,
  }) {
    final themePalette = theme.palette(isDark);
    final altPalette = theme.palette(!isDark);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected ? palette.accentColor : (isDark ? Colors.white.withValues(alpha: 0.16) : Colors.black.withValues(alpha: 0.08)),
            width: isSelected ? 2.2 : 1.0,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // 1. Live Miniature Textured Artwork Preview
              LivingThemeTextureLayer(
                themeId: theme.id,
                palette: themePalette,
                isDark: isDark,
                performance: ThemePerformanceLevel.full,
              ),

              // 2. Authentic Miniature UI Card Preview (badge + stitched/elevated card + real CTA pills)
              Positioned(
                top: 12,
                left: 10,
                right: 10,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Today',
                          style: TextStyle(
                            fontFamily: themePalette.useSerifHeadings ? 'Georgia' : null,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: themePalette.primaryText,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: ShapeDecoration(
                            color: themePalette.resolvedBadgeBg(isDark),
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            'Day 41 ✦',
                            style: TextStyle(
                              fontSize: 7.5,
                              fontWeight: FontWeight.w700,
                              color: themePalette.resolvedBadgeText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    CustomPaint(
                      foregroundPainter: themePalette.useStitchedBorder
                          ? StitchedBorderPainter(
                              color: themePalette.crispBorderColor(isDark).withValues(alpha: 0.78),
                              radius: 12,
                              inset: 3.0,
                              dashLength: 3.5,
                              dashGap: 2.5,
                              strokeWidth: 0.9,
                            )
                          : null,
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: themePalette.flatSurfaceColor(isDark),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: themePalette.crispBorderColor(isDark).withValues(
                              alpha: themePalette.useStitchedBorder ? 0.35 : 1.0,
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                decoration: ShapeDecoration(
                                  color: themePalette.resolvedPrimaryButtonBg,
                                  shape: const StadiumBorder(),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Hello',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w700,
                                    color: ThemePalette.contrastTextOn(themePalette.resolvedPrimaryButtonBg),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 4),
                                decoration: ShapeDecoration(
                                  color: themePalette.resolvedSecondaryButtonBg(isDark),
                                  shape: const StadiumBorder(),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'Mood',
                                  style: TextStyle(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w700,
                                    color: ThemePalette.contrastTextOn(
                                      themePalette.resolvedSecondaryButtonBg(isDark),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 3. Selection Indicator Badge
              if (isSelected)
                Positioned(
                  bottom: 62,
                  right: 10,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: themePalette.accentColor,
                    ),
                    child: Icon(
                      Icons.check_rounded,
                      size: 13,
                      color: themePalette.onAccentText,
                    ),
                  ),
                ),

              // 4. Content (Emoji, Name, Description)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                  color: themePalette.flatSurfaceColor(isDark).withValues(alpha: 0.92),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Text(
                            theme.emoji,
                            style: const TextStyle(fontSize: 15),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              theme.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: themePalette.primaryText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        theme.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 9.5,
                          height: 1.2,
                          color: themePalette.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

}
