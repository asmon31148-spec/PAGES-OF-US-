import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../providers/theme_provider.dart';
import '../../theme/models/app_theme_data.dart';
import '../../theme/models/theme_palette.dart';

/// Crisp, GPU-light living theme atmosphere using each theme's real palette gradient
/// without expensive blur filters or 60fps animation tickers.
class SharedLivingThemeBackground extends StatelessWidget {
  final Widget child;
  final bool isPaused;

  const SharedLivingThemeBackground({
    super.key,
    required this.child,
    this.isPaused = false,
  });

  static BoxDecoration buildAtmosphereDecoration(ThemePalette palette, bool isDark) {
    final c0 = palette.gradientColors.isNotEmpty ? palette.gradientColors[0] : palette.accentColor;
    final c1 = palette.gradientColors.length > 1 ? palette.gradientColors[1] : c0;
    final c2 = palette.gradientColors.length > 2 ? palette.gradientColors[2] : c1;

    final baseCanvas = isDark
        ? Color.alphaBlend(
            palette.canvasBackground.withValues(alpha: 0.45),
            const Color(0xFF0D0F15),
          )
        : Color.alphaBlend(
            palette.canvasBackground.withValues(alpha: 0.46),
            const Color(0xFFF6F3EF),
          );

    final topColor = Color.alphaBlend(
      c0.withValues(alpha: isDark ? 0.24 : 0.055),
      baseCanvas,
    );
    final midColor = Color.alphaBlend(
      c1.withValues(alpha: isDark ? 0.14 : 0.025),
      baseCanvas,
    );
    final bottomColor = Color.alphaBlend(
      c2.withValues(alpha: isDark ? 0.20 : 0.045),
      baseCanvas,
    );

    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [topColor, midColor, baseCanvas, bottomColor],
        stops: const [0.0, 0.34, 0.66, 1.0],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final themeId = themeProvider.themeId;
    final perf = themeProvider.performanceLevel;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: LivingThemeTextureLayer(
            themeId: themeId,
            palette: palette,
            isDark: isDark,
            performance: perf,
          ),
        ),
        if (themeProvider.isEyeComfort)
          IgnorePointer(
            child: ColoredBox(
              color: isDark
                  ? const Color(0xFF1F160E).withValues(alpha: 0.16)
                  : const Color(0xFFFBF3E6).withValues(alpha: 0.24),
            ),
          ),
        RepaintBoundary(child: child),
      ],
    );
  }
}

/// Reusable textured artistic canvas (watercolor washes, fine linen paper grain,
/// botanical contours, or dreamy twilight skyscape) used globally and in theme previews.
class LivingThemeTextureLayer extends StatelessWidget {
  final String themeId;
  final ThemePalette palette;
  final bool isDark;
  final ThemePerformanceLevel performance;

  const LivingThemeTextureLayer({
    super.key,
    required this.themeId,
    required this.palette,
    required this.isDark,
    this.performance = ThemePerformanceLevel.full,
  });

  @override
  Widget build(BuildContext context) {
    final c0 = palette.gradientColors.isNotEmpty ? palette.gradientColors[0] : palette.accentColor;
    final c2 = palette.gradientColors.length > 2 ? palette.gradientColors[2] : c0;

    return DecoratedBox(
      decoration: SharedLivingThemeBackground.buildAtmosphereDecoration(palette, isDark),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(-0.75, -0.78),
                radius: 1.05,
                colors: [
                  c0.withValues(alpha: isDark ? 0.22 : 0.045),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.80, 0.72),
                radius: 1.0,
                colors: [
                  c2.withValues(alpha: isDark ? 0.18 : 0.035),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          if (performance != ThemePerformanceLevel.batterySaver)
            CustomPaint(
              painter: _LivingThemeTexturePainter(
                themeId: themeId,
                palette: palette,
                isDark: isDark,
                dense: performance == ThemePerformanceLevel.full,
              ),
            ),
        ],
      ),
    );
  }
}

class _LivingThemeTexturePainter extends CustomPainter {
  final String themeId;
  final ThemePalette palette;
  final bool isDark;
  final bool dense;

  _LivingThemeTexturePainter({
    required this.themeId,
    required this.palette,
    required this.isDark,
    required this.dense,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c0 = palette.gradientColors.isNotEmpty ? palette.gradientColors[0] : palette.accentColor;
    final c1 = palette.gradientColors.length > 1 ? palette.gradientColors[1] : palette.iconColor;
    final c2 = palette.gradientColors.length > 2 ? palette.gradientColors[2] : c1;

    final isBotanical = themeId.contains('cherry') ||
        themeId.contains('rose') ||
        themeId.contains('forest') ||
        themeId.contains('mint');
    final isSkyscape = themeId.contains('midnight') ||
        themeId.contains('northern') ||
        themeId.contains('moonlit') ||
        themeId.contains('ocean') ||
        themeId.contains('lavender');

    final washPaint = Paint()..style = PaintingStyle.fill;
    washPaint.color = c0.withValues(alpha: isDark ? 0.08 : 0.07);
    canvas.drawCircle(Offset(size.width * 0.16, size.height * 0.18), size.width * 0.42, washPaint);
    washPaint.color = c2.withValues(alpha: isDark ? 0.07 : 0.06);
    canvas.drawCircle(Offset(size.width * 0.86, size.height * 0.74), size.width * 0.46, washPaint);

    final motifStroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = palette.accentColor.withValues(alpha: isDark ? 0.09 : 0.10);

    if (isBotanical) {
      final path = Path()
        ..moveTo(size.width * 0.78, 0)
        ..quadraticBezierTo(size.width * 0.92, size.height * 0.14, size.width * 0.72, size.height * 0.28);
      canvas.drawPath(path, motifStroke);

      final petalPaint = Paint()
        ..style = PaintingStyle.fill
        ..color = palette.accentColor.withValues(alpha: isDark ? 0.07 : 0.08);
      for (int i = 0; i < (dense ? 6 : 3); i++) {
        final cx = size.width * (0.14 + (i * 0.15) % 0.8);
        final cy = size.height * (0.12 + ((i * 23) % 70) / 100.0);
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(i * 0.7);
        canvas.drawOval(const Rect.fromLTWH(-9, -4, 18, 8), petalPaint);
        canvas.restore();
      }
    } else if (isSkyscape) {
      final wave = Path()
        ..moveTo(0, size.height * 0.72)
        ..quadraticBezierTo(size.width * 0.35, size.height * 0.65, size.width * 0.68, size.height * 0.74)
        ..quadraticBezierTo(size.width * 0.86, size.height * 0.78, size.width, size.height * 0.70);
      canvas.drawPath(wave, motifStroke);

      final starPaint = Paint()
        ..color = (isDark ? Colors.white : palette.accentColor).withValues(alpha: isDark ? 0.18 : 0.12);
      final rnd = math.Random(themeId.hashCode);
      final count = dense ? 24 : 12;
      for (int i = 0; i < count; i++) {
        final sx = rnd.nextDouble() * size.width;
        final sy = rnd.nextDouble() * size.height * 0.65;
        final r = 0.7 + rnd.nextDouble() * 1.1;
        canvas.drawCircle(Offset(sx, sy), r, starPaint);
      }
    } else {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(size.width * 0.88, size.height * 0.12), radius: size.width * 0.34),
        math.pi * 0.45,
        math.pi * 0.65,
        false,
        motifStroke,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(size.width * 0.10, size.height * 0.88), radius: size.width * 0.38),
        -math.pi * 0.55,
        math.pi * 0.65,
        false,
        motifStroke,
      );
    }

    if (dense) {
      final grainPaint = Paint()
        ..color = (isDark ? Colors.white : palette.primaryText).withValues(alpha: isDark ? 0.025 : 0.028);
      final grainRnd = math.Random(42);
      for (int i = 0; i < 110; i++) {
        final gx = grainRnd.nextDouble() * size.width;
        final gy = grainRnd.nextDouble() * size.height;
        canvas.drawCircle(Offset(gx, gy), 0.75, grainPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LivingThemeTexturePainter oldDelegate) {
    return oldDelegate.themeId != themeId ||
        oldDelegate.palette != palette ||
        oldDelegate.isDark != isDark ||
        oldDelegate.dense != dense;
  }
}

class LivingAtmospherePainter extends CustomPainter {
  final double progress;
  final ThemePalette palette;
  final ThemePerformanceLevel performance;
  final bool isDark;

  LivingAtmospherePainter({
    required this.progress,
    required this.palette,
    required this.performance,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c0 = palette.gradientColors.isNotEmpty ? palette.gradientColors[0] : palette.accentColor;
    final c1 = palette.gradientColors.length > 1 ? palette.gradientColors[1] : c0;
    final c2 = palette.gradientColors.length > 2 ? palette.gradientColors[2] : c1;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(c0.withValues(alpha: isDark ? 0.45 : 0.36), palette.canvasBackground),
          Color.alphaBlend(c1.withValues(alpha: isDark ? 0.30 : 0.24), palette.canvasBackground),
          Color.alphaBlend(c2.withValues(alpha: isDark ? 0.38 : 0.28), palette.canvasBackground),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant LivingAtmospherePainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.isDark != isDark;
  }
}

class StaticAtmospherePainter extends CustomPainter {
  final ThemePalette palette;
  final bool isDark;

  StaticAtmospherePainter({
    required this.palette,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final c0 = palette.gradientColors.isNotEmpty ? palette.gradientColors[0] : palette.accentColor;
    final c1 = palette.gradientColors.length > 1 ? palette.gradientColors[1] : c0;
    final c2 = palette.gradientColors.length > 2 ? palette.gradientColors[2] : c1;
    final paint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.alphaBlend(c0.withValues(alpha: isDark ? 0.48 : 0.38), palette.canvasBackground),
          Color.alphaBlend(c1.withValues(alpha: isDark ? 0.32 : 0.26), palette.canvasBackground),
          Color.alphaBlend(c2.withValues(alpha: isDark ? 0.40 : 0.30), palette.canvasBackground),
        ],
      ).createShader(rect);
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant StaticAtmospherePainter oldDelegate) {
    return oldDelegate.palette != palette || oldDelegate.isDark != isDark;
  }
}

class LivingAtmospherePreview extends StatelessWidget {
  final ThemePalette palette;
  final ThemePerformanceLevel performance;
  final bool isDark;
  final double height;

  const LivingAtmospherePreview({
    super.key,
    required this.palette,
    required this.performance,
    required this.isDark,
    this.height = 120,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: StaticAtmospherePainter(palette: palette, isDark: isDark),
      ),
    );
  }
}
