import 'package:flutter/material.dart';

class WashiTapeStrip extends StatelessWidget {
  final Color color;
  final bool isDark;
  const WashiTapeStrip({super.key, required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.02,
      child: Container(
        width: 96,
        height: 20,
        decoration: BoxDecoration(
          color: color.withValues(alpha: isDark ? 0.55 : 0.72),
          borderRadius: BorderRadius.circular(3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(
              7,
              (_) => Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: isDark ? 0.45 : 0.75),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class CutePostageStamp extends StatelessWidget {
  final Color blush;
  final bool isDark;
  const CutePostageStamp({super.key, required this.blush, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.06,
      child: Container(
        width: 56,
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D2226) : const Color(0xFFFFF5F8),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: blush.withValues(alpha: 0.65),
            width: 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 30,
              decoration: BoxDecoration(
                color: blush.withValues(alpha: isDark ? 0.22 : 0.18),
                borderRadius: BorderRadius.circular(3),
              ),
              child: Icon(Icons.local_florist_rounded, size: 18, color: blush),
            ),
            const SizedBox(height: 2),
            Text(
              'with love',
              style: TextStyle(
                fontFamily: 'Georgia',
                fontStyle: FontStyle.italic,
                fontSize: 8.5,
                color: blush,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class WavyHeartUnderlinePainter extends CustomPainter {
  final Color color;
  const WavyHeartUnderlinePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.85)
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path()..moveTo(0, size.height * 0.55);
    path.quadraticBezierTo(
      size.width * 0.22,
      size.height * 0.05,
      size.width * 0.44,
      size.height * 0.55,
    );
    path.quadraticBezierTo(
      size.width * 0.64,
      size.height * 0.95,
      size.width * 0.82,
      size.height * 0.50,
    );
    canvas.drawPath(path, paint);

    final hx = size.width * 0.92;
    final hy = size.height * 0.52;
    final heartPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final heart = Path()
      ..moveTo(hx, hy + 3.5)
      ..cubicTo(hx - 5.5, hy, hx - 5.5, hy - 4.5, hx, hy - 1.5)
      ..cubicTo(hx + 5.5, hy - 4.5, hx + 5.5, hy, hx, hy + 3.5)
      ..close();
    canvas.drawPath(heart, heartPaint);
  }

  @override
  bool shouldRepaint(covariant WavyHeartUnderlinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class StationeryPaperPainter extends CustomPainter {
  final Color ruleColor;
  final Color marginColor;
  final Color blushColor;
  final double lineHeight;
  final double topRuleOffset;

  const StationeryPaperPainter({
    required this.ruleColor,
    required this.marginColor,
    required this.blushColor,
    required this.lineHeight,
    required this.topRuleOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final marginPaint = Paint()
      ..color = marginColor
      ..strokeWidth = 1.0;
    canvas.drawLine(
      const Offset(24, 0),
      Offset(24, size.height),
      marginPaint,
    );

    final rulePaint = Paint()
      ..color = ruleColor
      ..strokeWidth = 0.9;
    final step = lineHeight.clamp(22.0, 42.0);
    for (double y = topRuleOffset; y < size.height - 28; y += step) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), rulePaint);
    }

    final stemPaint = Paint()
      ..color = const Color(0xFF93AD84).withValues(alpha: 0.65)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final stem = Path()
      ..moveTo(14, size.height - 14)
      ..quadraticBezierTo(34, size.height - 24, 52, size.height - 46);
    canvas.drawPath(stem, stemPaint);

    final leafPaint = Paint()
      ..color = const Color(0xFFA7C198).withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;
    canvas.drawOval(Rect.fromCenter(center: Offset(28, size.height - 26), width: 12, height: 6), leafPaint);
    canvas.drawOval(Rect.fromCenter(center: Offset(44, size.height - 32), width: 11, height: 5.5), leafPaint);

    void drawFlower(Offset c, double r) {
      final petalPaint = Paint()
        ..color = blushColor.withValues(alpha: 0.72)
        ..style = PaintingStyle.fill;
      for (int i = 0; i < 5; i++) {
        final dx = r * 0.85 * (i == 0 ? 1 : (i == 1 ? 0.31 : i == 2 ? -0.81 : i == 3 ? -0.81 : 0.31));
        final dy = r * 0.85 * (i == 0 ? 0 : (i == 1 ? 0.95 : i == 2 ? 0.59 : i == 3 ? -0.59 : -0.95));
        canvas.drawCircle(Offset(c.dx + dx, c.dy + dy), r * 0.52, petalPaint);
      }
      canvas.drawCircle(c, r * 0.36, Paint()..color = const Color(0xFFF4D37C));
    }

    drawFlower(Offset(26, size.height - 20), 6.2);
    drawFlower(Offset(42, size.height - 22), 4.6);
    drawFlower(Offset(50, size.height - 42), 3.8);
  }

  @override
  bool shouldRepaint(covariant StationeryPaperPainter oldDelegate) =>
      oldDelegate.ruleColor != ruleColor ||
      oldDelegate.marginColor != marginColor ||
      oldDelegate.blushColor != blushColor ||
      oldDelegate.lineHeight != lineHeight;
}

class PolkaDotBackdropPainter extends CustomPainter {
  final Color bg;
  final Color dot;
  const PolkaDotBackdropPainter({required this.bg, required this.dot});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = bg);
    final p = Paint()..color = dot;
    const spacing = 22.0;
    for (double y = 10; y < size.height; y += spacing) {
      for (double x = 10; x < size.width; x += spacing) {
        canvas.drawCircle(Offset(x, y), 1.9, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant PolkaDotBackdropPainter oldDelegate) =>
      oldDelegate.bg != bg || oldDelegate.dot != dot;
}

class ReaderRuledLinesPainter extends CustomPainter {
  final Color ruleColor;
  final double lineHeight;
  final double topOffset;
  const ReaderRuledLinesPainter({
    required this.ruleColor,
    required this.lineHeight,
    required this.topOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = ruleColor
      ..strokeWidth = 0.9;
    final step = lineHeight.clamp(24.0, 44.0);
    for (double y = topOffset; y < size.height - 16; y += step) {
      canvas.drawLine(Offset(24, y), Offset(size.width - 20, y), p);
    }
  }

  @override
  bool shouldRepaint(covariant ReaderRuledLinesPainter oldDelegate) =>
      oldDelegate.ruleColor != ruleColor || oldDelegate.lineHeight != lineHeight;
}

class StripedWashiTape extends StatelessWidget {
  final Color color;
  final bool isDark;
  const StripedWashiTape({super.key, required this.color, required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.03,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          width: 96,
          height: 20,
          child: CustomPaint(
            painter: _DiagonalTapePainter(
              baseColor: color.withValues(alpha: isDark ? 0.52 : 0.72),
              stripeColor: Colors.white.withValues(alpha: isDark ? 0.25 : 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class _DiagonalTapePainter extends CustomPainter {
  final Color baseColor;
  final Color stripeColor;
  const _DiagonalTapePainter({required this.baseColor, required this.stripeColor});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = baseColor);
    final p = Paint()
      ..color = stripeColor
      ..strokeWidth = 6.0;
    for (double x = -20; x < size.width + 20; x += 15) {
      canvas.drawLine(Offset(x, 0), Offset(x + 14, size.height), p);
    }
  }

  @override
  bool shouldRepaint(covariant _DiagonalTapePainter oldDelegate) =>
      oldDelegate.baseColor != baseColor || oldDelegate.stripeColor != stripeColor;
}

class HeartPostageStamp extends StatelessWidget {
  final Color blush;
  final Color berry;
  final bool isDark;
  const HeartPostageStamp({
    super.key,
    required this.blush,
    required this.berry,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: 0.08,
      child: Container(
        width: 58,
        height: 64,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2D2226) : const Color(0xFFFFF6F8),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: blush.withValues(alpha: 0.85),
            width: 1.8,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: blush.withValues(alpha: isDark ? 0.24 : 0.26),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Center(
            child: Icon(Icons.favorite_rounded, size: 22, color: berry),
          ),
        ),
      ),
    );
  }
}

class MiniPinkFlower extends StatelessWidget {
  final Color blush;
  final double size;
  const MiniPinkFlower({super.key, required this.blush, required this.size});

  @override
  Widget build(BuildContext context) {
    return Icon(Icons.local_florist_rounded, size: size, color: blush);
  }
}

class ReaderDockCircle extends StatelessWidget {
  final Color bg;
  final VoidCallback onTap;
  final Widget child;
  const ReaderDockCircle({
    super.key,
    required this.bg,
    required this.onTap,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 42,
          height: 42,
          child: Center(child: child),
        ),
      ),
    );
  }
}
