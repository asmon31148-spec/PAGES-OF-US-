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
    if (palette.surfaceStyle == ThemeSurfaceStyle.clean) {
      return BoxDecoration(color: palette.canvasBackground);
    }
    if (palette.surfaceStyle == ThemeSurfaceStyle.warmPaper) {
      final top = isDark
          ? Color.alphaBlend(const Color(0xFF28221D).withValues(alpha: 0.45), palette.canvasBackground)
          : Color.alphaBlend(const Color(0xFFFFFDF9).withValues(alpha: 0.40), palette.canvasBackground);
      return BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [top, palette.canvasBackground],
        ),
      );
    }

    // stitchedLinen
    return BoxDecoration(color: palette.canvasBackground);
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
    if (palette.surfaceStyle == ThemeSurfaceStyle.clean) {
      return DecoratedBox(
        decoration: SharedLivingThemeBackground.buildAtmosphereDecoration(palette, isDark),
      );
    }

    return DecoratedBox(
      decoration: SharedLivingThemeBackground.buildAtmosphereDecoration(palette, isDark),
      child: performance == ThemePerformanceLevel.batterySaver
          ? const SizedBox.shrink()
          : CustomPaint(
              painter: _LivingThemeTexturePainter(
                themeId: themeId,
                palette: palette,
                isDark: isDark,
                dense: performance == ThemePerformanceLevel.full,
              ),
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
    if (palette.surfaceStyle == ThemeSurfaceStyle.stitchedLinen) {
      _paintWovenLinen(canvas, size);
      _paintBotanicalEmbroidery(canvas, size);
      return;
    }

    // warmPaper: warm stationery paper grain + soft ambient glow
    final warmWash = Paint()
      ..color = (isDark ? const Color(0xFF3B2E25) : const Color(0xFFFFFBF2))
          .withValues(alpha: isDark ? 0.14 : 0.25);
    canvas.drawCircle(Offset(size.width * 0.2, size.height * 0.12), size.width * 0.45, warmWash);
    final grainPaint = Paint()
      ..color = (isDark ? Colors.white : const Color(0xFF4A3D31))
          .withValues(alpha: isDark ? 0.025 : 0.032);
    final grainRnd = math.Random(42);
    for (int i = 0; i < 160; i++) {
      final gx = grainRnd.nextDouble() * size.width;
      final gy = grainRnd.nextDouble() * size.height;
      canvas.drawCircle(Offset(gx, gy), 0.75, grainPaint);
    }
  }

  void _paintWovenLinen(Canvas canvas, Size size) {
    final threadColor = (isDark ? Colors.white : const Color(0xFF5D4E3E))
        .withValues(alpha: isDark ? 0.042 : 0.055);
    final weavePaint = Paint()
      ..color = threadColor
      ..strokeWidth = 0.75;

    final step = dense ? 8.0 : 12.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), weavePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), weavePaint);
    }
  }

  void _paintBotanicalEmbroidery(Canvas canvas, Size size) {
    final twigColor = isDark
        ? const Color(0xFF8C6E58).withValues(alpha: 0.62)
        : const Color(0xFF8C6E58).withValues(alpha: 0.48);
    final leafColor = isDark
        ? const Color(0xFF729674).withValues(alpha: 0.62)
        : const Color(0xFF7A9A77).withValues(alpha: 0.56);
    final rosePetal = isDark
        ? const Color(0xFFC98B95).withValues(alpha: 0.66)
        : const Color(0xFFDBA4AA).withValues(alpha: 0.72);
    final bluePetal = isDark
        ? const Color(0xFF84A6C4).withValues(alpha: 0.66)
        : const Color(0xFFA0BDD6).withValues(alpha: 0.72);
    final lavenderPetal = isDark
        ? const Color(0xFFA894C4).withValues(alpha: 0.62)
        : const Color(0xFFC4B3DB).withValues(alpha: 0.68);
    final goldThread = isDark
        ? const Color(0xFFE0BE76).withValues(alpha: 0.72)
        : const Color(0xFFC9A255).withValues(alpha: 0.68);

    final twigPaint = Paint()
      ..color = twigColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    // Lush corner & margin embroidered branches
    final branches = [
      Path()
        ..moveTo(0, size.height * 0.16)
        ..quadraticBezierTo(size.width * 0.14, size.height * 0.13, size.width * 0.25, size.height * 0.05),
      Path()
        ..moveTo(size.width, size.height * 0.18)
        ..quadraticBezierTo(size.width * 0.85, size.height * 0.14, size.width * 0.74, size.height * 0.055),
      Path()
        ..moveTo(0, size.height * 0.82)
        ..quadraticBezierTo(size.width * 0.13, size.height * 0.86, size.width * 0.22, size.height * 0.94),
      Path()
        ..moveTo(size.width, size.height * 0.81)
        ..quadraticBezierTo(size.width * 0.86, size.height * 0.85, size.width * 0.76, size.height * 0.93),
      Path()
        ..moveTo(0, size.height * 0.44)
        ..quadraticBezierTo(size.width * 0.04, size.height * 0.49, size.width * 0.02, size.height * 0.56),
      Path()
        ..moveTo(size.width, size.height * 0.46)
        ..quadraticBezierTo(size.width * 0.96, size.height * 0.52, size.width * 0.98, size.height * 0.59),
    ];
    for (final b in branches) {
      canvas.drawPath(b, twigPaint);
    }

    void drawLeaf(Offset center, double angle, {double scale = 1.0}) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        Rect.fromLTWH(-8 * scale, -3.5 * scale, 16 * scale, 7 * scale),
        Paint()..color = leafColor,
      );
      canvas.restore();
    }

    drawLeaf(Offset(size.width * 0.06, size.height * 0.13), -0.6);
    drawLeaf(Offset(size.width * 0.14, size.height * 0.10), 0.35);
    drawLeaf(Offset(size.width * 0.20, size.height * 0.07), -0.35, scale: 0.85);
    drawLeaf(Offset(size.width * 0.93, size.height * 0.15), 0.55);
    drawLeaf(Offset(size.width * 0.85, size.height * 0.10), -0.4);
    drawLeaf(Offset(size.width * 0.79, size.height * 0.07), 0.3, scale: 0.85);
    drawLeaf(Offset(size.width * 0.07, size.height * 0.85), 0.45);
    drawLeaf(Offset(size.width * 0.15, size.height * 0.90), -0.35);
    drawLeaf(Offset(size.width * 0.92, size.height * 0.84), -0.45);
    drawLeaf(Offset(size.width * 0.84, size.height * 0.89), 0.35);
    drawLeaf(Offset(size.width * 0.02, size.height * 0.48), 0.7, scale: 0.85);
    drawLeaf(Offset(size.width * 0.98, size.height * 0.51), -0.7, scale: 0.85);

    void drawBlossom(Offset center, Color petalColor, double radius) {
      final p = Paint()..color = petalColor;
      for (int i = 0; i < 5; i++) {
        final a = (i * 2 * math.pi) / 5;
        final offset = Offset(
          center.dx + math.cos(a) * radius * 0.65,
          center.dy + math.sin(a) * radius * 0.65,
        );
        canvas.drawCircle(offset, radius * 0.48, p);
      }
      canvas.drawCircle(center, radius * 0.32, Paint()..color = goldThread);
    }

    drawBlossom(Offset(size.width * 0.09, size.height * 0.085), rosePetal, 9.5);
    drawBlossom(Offset(size.width * 0.91, size.height * 0.08), bluePetal, 9.0);
    drawBlossom(Offset(size.width * 0.83, size.height * 0.13), lavenderPetal, 7.2);
    drawBlossom(Offset(size.width * 0.16, size.height * 0.14), bluePetal, 7.0);
    drawBlossom(Offset(size.width * 0.06, size.height * 0.90), lavenderPetal, 8.8);
    drawBlossom(Offset(size.width * 0.92, size.height * 0.89), rosePetal, 9.2);
    drawBlossom(Offset(size.width * 0.17, size.height * 0.87), rosePetal, 6.8);
    drawBlossom(Offset(size.width * 0.82, size.height * 0.86), bluePetal, 6.8);

    void drawStarStitch(Offset c, double r) {
      final sp = Paint()
        ..color = goldThread
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), sp);
      canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), sp);
      canvas.drawLine(Offset(c.dx - r * 0.65, c.dy - r * 0.65), Offset(c.dx + r * 0.65, c.dy + r * 0.65), sp);
      canvas.drawLine(Offset(c.dx + r * 0.65, c.dy - r * 0.65), Offset(c.dx - r * 0.65, c.dy + r * 0.65), sp);
    }

    drawStarStitch(Offset(size.width * 0.28, size.height * 0.065), 4.8);
    drawStarStitch(Offset(size.width * 0.68, size.height * 0.055), 4.2);
    drawStarStitch(Offset(size.width * 0.48, size.height * 0.085), 3.4);
    drawStarStitch(Offset(size.width * 0.03, size.height * 0.43), 4.0);
    drawStarStitch(Offset(size.width * 0.96, size.height * 0.56), 4.0);
    drawStarStitch(Offset(size.width * 0.27, size.height * 0.92), 4.2);
    drawStarStitch(Offset(size.width * 0.72, size.height * 0.91), 4.0);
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
