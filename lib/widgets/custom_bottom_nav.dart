import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/theme_provider.dart';
import 'editorial_ui.dart';

class CustomBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTabSelected;

  const CustomBottomNav({
    super.key,
    required this.currentIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;

    final tabs = [
      {
        'label': 'Today',
        'icon': Icons.home_rounded,
        'unselectedIcon': Icons.home_outlined,
      },
      {
        'label': 'World',
        'icon': Icons.public_rounded,
        'unselectedIcon': Icons.public_outlined,
      },
      {
        'label': 'Library',
        'icon': Icons.auto_stories_rounded,
        'unselectedIcon': Icons.auto_stories_outlined,
      },
      {
        'label': 'Vault',
        'icon': Icons.lock_rounded,
        'unselectedIcon': Icons.lock_outline_rounded,
      },
      {
        'label': 'Together',
        'icon': Icons.favorite_rounded,
        'unselectedIcon': Icons.favorite_outline_rounded,
      },
    ];

    final barBase = themeProvider.isEyeComfort && !isDark
        ? const Color(0xFFFFFBF5).withValues(alpha: 0.97)
        : palette.cardBackground.withValues(alpha: isDark ? 0.96 : 0.98);

    return Container(
      decoration: BoxDecoration(
        color: barBase,
        border: Border(
          top: BorderSide(
            color: palette.crispBorderColor(isDark),
            width: 1.0,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: List.generate(tabs.length, (index) {
              final isSelected = currentIndex == index;
              final tab = tabs[index];

              final iconColor = isSelected
                  ? palette.accentColor
                  : palette.secondaryText;

              final textColor = isSelected
                  ? palette.accentColor
                  : palette.secondaryText;

              final stitched = palette.useStitchedBorder;

              Widget pill = AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: isSelected && stitched
                      ? palette.accentColor.withValues(alpha: isDark ? 0.16 : 0.11)
                      : Colors.transparent,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedScale(
                      scale: isSelected ? 1.08 : 1.0,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        (isSelected ? tab['icon'] : tab['unselectedIcon']) as IconData,
                        size: 20,
                        color: iconColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tab['label'] as String,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                        color: textColor,
                        letterSpacing: 0.1,
                      ),
                    ),
                    const SizedBox(height: 2),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: isSelected && !stitched ? 4 : 0,
                      height: 4,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.accentColor,
                      ),
                    ),
                  ],
                ),
              );

              if (isSelected && stitched) {
                pill = CustomPaint(
                  foregroundPainter: StitchedBorderPainter(
                    color: palette.crispBorderColor(isDark).withValues(alpha: 0.75),
                    radius: 14,
                    inset: 2.0,
                    dashLength: 3.5,
                    dashGap: 2.5,
                    strokeWidth: 0.9,
                  ),
                  child: pill,
                );
              }

              return Expanded(
                child: TactileTap(
                  pressedScale: 0.90,
                  onTap: () => onTabSelected(index),
                  child: Center(child: pill),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}
