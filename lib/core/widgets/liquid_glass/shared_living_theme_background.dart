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

    // warmPaper: ultra-subtle stationery grain only
    if (dense) {
      final grainPaint = Paint()
        ..color = (isDark ? Colors.white : palette.primaryText)
            .withValues(alpha: isDark ? 0.018 : 0.022);
      final grainRnd = math.Random(42);
      for (int i = 0; i < 90; i++) {
        final gx = grainRnd.nextDouble() * size.width;
        final gy = grainRnd.nextDouble() * size.height;
        canvas.drawCircle(Offset(gx, gy), 0.7, grainPaint);
      }
    }
  }

  void _paintWovenLinen(Canvas canvas, Size size) {
    final threadColor = (isDark ? Colors.white : const Color(0xFF6B5D4D))
        .withValues(alpha: isDark ? 0.028 : 0.038);
    final weavePaint = Paint()
      ..color = threadColor
      ..strokeWidth = 0.65;

    final step = dense ? 10.0 : 16.0;
    for (double x = 0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), weavePaint);
    }
    for (double y = 0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), weavePaint);
    }
  }

  void _paintBotanicalEmbroidery(Canvas canvas, Size size) {
    final twigColor = isDark
        ? const Color(0xFF7B6150).withValues(alpha: 0.45)
        : const Color(0xFF8C6E58).withValues(alpha: 0.36);
    final leafColor = isDark
        ? const Color(0xFF6C8A6D).withValues(alpha: 0.48)
        : const Color(0xFF7E997B).withValues(alpha: 0.42);
    final rosePetal = isDark
        ? const Color(0xFFB8838B).withValues(alpha: 0.50)
        : const Color(0xFFD69FA4).withValues(alpha: 0.55);
    final bluePetal = isDark
        ? const Color(0xFF7F9BB5).withValues(alpha: 0.50)
        : const Color(0xFF9FB8CF).withValues(alpha: 0.55);
    final goldThread = isDark
        ? const Color(0xFFD4B475).withValues(alpha: 0.55)
        : const Color(0xFFC7A45E).withValues(alpha: 0.52);

    final twigPaint = Paint()
      ..color = twigColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    // Top-left & top-right delicate embroidered corner twigs
    final leftTwig = Path()
      ..moveTo(0, size.height * 0.14)
      ..quadraticBezierTo(size.width * 0.11, size.height * 0.11, size.width * 0.19, size.height * 0.04);
    canvas.drawPath(leftTwig, twigPaint);

    final rightTwig = Path()
      ..moveTo(size.width, size.height * 0.16)
      ..quadraticBezierTo(size.width * 0.88, size.height * 0.12, size.width * 0.79, size.height * 0.05);
    canvas.drawPath(rightTwig, twigPaint);

    // Bottom edge botanical sprays
    final bottomLeftTwig = Path()
      ..moveTo(0, size.height * 0.85)
      ..quadraticBezierTo(size.width * 0.10, size.height * 0.88, size.width * 0.18, size.height * 0.94);
    canvas.drawPath(bottomLeftTwig, twigPaint);

    final bottomRightTwig = Path()
      ..moveTo(size.width, size.height * 0.84)
      ..quadraticBezierTo(size.width * 0.89, size.height * 0.87, size.width * 0.81, size.height * 0.93);
    canvas.drawPath(bottomRightTwig, twigPaint);

    // Embroidered leaves along the edge twigs
    void drawLeaf(Offset center, double angle) {
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(angle);
      canvas.drawOval(
        const Rect.fromLTWH(-7, -3, 14, 6),
        Paint()..color = leafColor,
      );
      canvas.restore();
    }

    drawLeaf(Offset(size.width * 0.06, size.height * 0.11), -0.6);
    drawLeaf(Offset(size.width * 0.13, size.height * 0.08), 0.35);
    drawLeaf(Offset(size.width * 0.93, size.height * 0.13), 0.5);
    drawLeaf(Offset(size.width * 0.85, size.height * 0.08), -0.4);
    drawLeaf(Offset(size.width * 0.07, size.height * 0.89), 0.4);
    drawLeaf(Offset(size.width * 0.92, size.height * 0.88), -0.45);

    // Tiny 5-petal embroidered blossoms near corners
    void drawBlossom(Offset center, Color petalColor, double radius) {
      final p = Paint()..color = petalColor;
      for (int i = 0; i < 5; i++) {
        final a = (i * 2 * math.pi) / 5;
        final offset = Offset(
          center.dx + math.cos(a) * radius * 0.65,
          center.dy + math.sin(a) * radius * 0.65,
        );
        canvas.drawCircle(offset, radius * 0.46, p);
      }
      canvas.drawCircle(center, radius * 0.32, Paint()..color = goldThread);
    }

    drawBlossom(Offset(size.width * 0.09, size.height * 0.075), rosePetal, 7.5);
    drawBlossom(Offset(size.width * 0.90, size.height * 0.07), bluePetal, 7.0);
    drawBlossom(Offset(size.width * 0.06, size.height * 0.91), bluePetal, 6.8);
    drawBlossom(Offset(size.width * 0.91, size.height * 0.90), rosePetal, 7.2);

    // Subtle stitched star asterisks
    void drawStarStitch(Offset c, double r) {
      final sp = Paint()
        ..color = goldThread
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(c.dx - r, c.dy), Offset(c.dx + r, c.dy), sp);
      canvas.drawLine(Offset(c.dx, c.dy - r), Offset(c.dx, c.dy + r), sp);
      canvas.drawLine(Offset(c.dx - r * 0.65, c.dy - r * 0.65), Offset(c.dx + r * 0.65, c.dy + r * 0.65), sp);
      canvas.drawLine(Offset(c.dx + r * 0.65, c.dy - r * 0.65), Offset(c.dx - r * 0.65, c.dy + r * 0.65), sp);
    }

    drawStarStitch(Offset(size.width * 0.25, size.height * 0.055), 4.0);
    drawStarStitch(Offset(size.width * 0.72, size.height * 0.048), 3.6);
    if (dense) {
      drawStarStitch(Offset(size.width * 0.04, size.height * 0.45), 3.5);
      drawStarStitch(Offset(size.width * 0.95, size.height * 0.52), 3.5);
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
