import 'dart:math' as math;
import 'package:flutter/material.dart';

enum VaultCoverEffect { stars, hearts, petals, notes, shimmer }

class VaultCoverPreset {
  final String id;
  final String label;
  final String assetPath;
  final Color glowColor;
  final VaultCoverEffect effect;

  const VaultCoverPreset({
    required this.id,
    required this.label,
    required this.assetPath,
    required this.glowColor,
    required this.effect,
  });

  String get token => 'preset:$id';
}

/// Curated 16 animated default Vault cover picks.
const List<VaultCoverPreset> kVaultCoverPresets = [
  VaultCoverPreset(
    id: 'couple_sky',
    label: 'Under One Sky',
    assetPath: 'assets/vault_covers/couple_sky.jpg',
    glowColor: Color(0xFFA78BFA),
    effect: VaultCoverEffect.stars,
  ),
  VaultCoverPreset(
    id: 'moon',
    label: 'Crescent Night',
    assetPath: 'assets/vault_covers/moon.jpg',
    glowColor: Color(0xFFFDE68A),
    effect: VaultCoverEffect.stars,
  ),
  VaultCoverPreset(
    id: 'kitty',
    label: 'Cozy Kitty',
    assetPath: 'assets/vault_covers/kitty.jpg',
    glowColor: Color(0xFFF472B6),
    effect: VaultCoverEffect.hearts,
  ),
  VaultCoverPreset(
    id: 'bouquet',
    label: 'Blush Bouquet',
    assetPath: 'assets/vault_covers/bouquet.jpg',
    glowColor: Color(0xFFF9A8D4),
    effect: VaultCoverEffect.petals,
  ),
  VaultCoverPreset(
    id: 'teddy',
    label: 'Warm Teddy',
    assetPath: 'assets/vault_covers/teddy.jpg',
    glowColor: Color(0xFFFDBA74),
    effect: VaultCoverEffect.hearts,
  ),
  VaultCoverPreset(
    id: 'daisies',
    label: 'Meadow Daisies',
    assetPath: 'assets/vault_covers/daisies.jpg',
    glowColor: Color(0xFFBEF264),
    effect: VaultCoverEffect.petals,
  ),
  VaultCoverPreset(
    id: 'wish_star',
    label: 'Wish Star',
    assetPath: 'assets/vault_covers/wish_star.jpg',
    glowColor: Color(0xFFC4B5FD),
    effect: VaultCoverEffect.stars,
  ),
  VaultCoverPreset(
    id: 'headphones',
    label: 'Our Soundtrack',
    assetPath: 'assets/vault_covers/headphones.jpg',
    glowColor: Color(0xFFD8B4FE),
    effect: VaultCoverEffect.notes,
  ),
  VaultCoverPreset(
    id: 'star_gaze',
    label: 'Starlight Gaze',
    assetPath: 'assets/vault_covers/star_gaze.jpg',
    glowColor: Color(0xFFA5B4FC),
    effect: VaultCoverEffect.stars,
  ),
  VaultCoverPreset(
    id: 'sunset',
    label: 'Dusk Horizon',
    assetPath: 'assets/vault_covers/sunset.jpg',
    glowColor: Color(0xFFFCA5A5),
    effect: VaultCoverEffect.shimmer,
  ),
  VaultCoverPreset(
    id: 'penguin',
    label: 'Heart Penguin',
    assetPath: 'assets/vault_covers/penguin.jpg',
    glowColor: Color(0xFFFB7185),
    effect: VaultCoverEffect.hearts,
  ),
  VaultCoverPreset(
    id: 'butterfly',
    label: 'Midnight Wing',
    assetPath: 'assets/vault_covers/butterfly.jpg',
    glowColor: Color(0xFFC084FC),
    effect: VaultCoverEffect.petals,
  ),
  VaultCoverPreset(
    id: 'sprout',
    label: 'Growing Us',
    assetPath: 'assets/vault_covers/sprout.jpg',
    glowColor: Color(0xFFD9F99D),
    effect: VaultCoverEffect.petals,
  ),
  VaultCoverPreset(
    id: 'star_jar',
    label: 'Jar of Stars',
    assetPath: 'assets/vault_covers/star_jar.jpg',
    glowColor: Color(0xFFFDE047),
    effect: VaultCoverEffect.stars,
  ),
  VaultCoverPreset(
    id: 'bunny',
    label: 'Sweet Bunny',
    assetPath: 'assets/vault_covers/bunny.jpg',
    glowColor: Color(0xFFF9A8D4),
    effect: VaultCoverEffect.hearts,
  ),
  VaultCoverPreset(
    id: 'orbit',
    label: 'Cosmic Orbit',
    assetPath: 'assets/vault_covers/orbit.jpg',
    glowColor: Color(0xFFC4B5FD),
    effect: VaultCoverEffect.stars,
  ),
];

/// Renders a default Vault cover preset with smooth 60fps Ken Burns motion
/// and tailored floating starlight, heart, petal, music note, or shimmer effects.
class AnimatedVaultCover extends StatefulWidget {
  final String coverToken;
  final BoxFit fit;
  final bool animate;

  const AnimatedVaultCover({
    super.key,
    required this.coverToken,
    this.fit = BoxFit.cover,
    this.animate = true,
  });

  static bool isPreset(String? url) =>
      url != null && url.startsWith('preset:');

  static VaultCoverPreset? presetFor(String? url) {
    if (!isPreset(url)) return null;
    final id = url!.substring('preset:'.length);
    for (final p in kVaultCoverPresets) {
      if (p.id == id) return p;
    }
    return kVaultCoverPresets.first;
  }

  @override
  State<AnimatedVaultCover> createState() => _AnimatedVaultCoverState();
}

class _AnimatedVaultCoverState extends State<AnimatedVaultCover>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    );
    if (widget.animate) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant AnimatedVaultCover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final preset = AnimatedVaultCover.presetFor(widget.coverToken) ??
        kVaultCoverPresets.first;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        final wave = math.sin(t * math.pi * 2);
        // Subtle 1.07 -> 1.13 zoom + gentle pan cleanly crops edge corners & feels alive
        final scale = 1.10 + (0.03 * wave);
        final dx = 0.018 * math.cos(t * math.pi * 2);
        final dy = 0.014 * wave;

        return ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              Transform.translate(
                offset: Offset(dx * 40, dy * 40),
                child: Transform.scale(
                  scale: scale,
                  child: child,
                ),
              ),
              if (widget.animate)
                CustomPaint(
                  painter: _VaultCoverEffectPainter(
                    progress: t,
                    effect: preset.effect,
                    glowColor: preset.glowColor,
                  ),
                ),
            ],
          ),
        );
      },
      child: Image.asset(
        preset.assetPath,
        fit: widget.fit,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

class _VaultCoverEffectPainter extends CustomPainter {
  final double progress;
  final VaultCoverEffect effect;
  final Color glowColor;

  _VaultCoverEffectPainter({
    required this.progress,
    required this.effect,
    required this.glowColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    switch (effect) {
      case VaultCoverEffect.stars:
        _paintStars(canvas, w, h);
        break;
      case VaultCoverEffect.hearts:
        _paintFloatingParticles(canvas, w, h, isHeart: true);
        break;
      case VaultCoverEffect.petals:
        _paintFloatingParticles(canvas, w, h, isHeart: false);
        break;
      case VaultCoverEffect.notes:
        _paintMusicPulse(canvas, w, h);
        break;
      case VaultCoverEffect.shimmer:
        _paintGoldenShimmer(canvas, w, h);
        break;
    }
  }

  void _paintStars(Canvas canvas, double w, double h) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 10; i++) {
      final seedX = ((i * 73 + 19) % 100) / 100.0;
      final seedY = ((i * 41 + 11) % 75) / 100.0;
      final twinkle =
          (0.5 + 0.5 * math.sin((progress * 2 * math.pi) + i * 1.3));
      paint.color = glowColor.withValues(alpha: 0.18 + 0.55 * twinkle);
      final r = 1.1 + 1.4 * twinkle;
      canvas.drawCircle(Offset(seedX * w, seedY * h), r, paint);
    }

    // Subtle shooting star sweep once per cycle
    if (progress < 0.28) {
      final s = progress / 0.28;
      final startX = w * (0.85 - 0.55 * s);
      final startY = h * (0.10 + 0.24 * s);
      final tailX = startX + w * 0.14;
      final tailY = startY - h * 0.06;
      final streakPaint = Paint()
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            Colors.white.withValues(alpha: (1.0 - s) * 0.85),
            Colors.transparent,
          ],
        ).createShader(Rect.fromPoints(Offset(startX, startY), Offset(tailX, tailY)));
      canvas.drawLine(Offset(startX, startY), Offset(tailX, tailY), streakPaint);
    }
  }

  void _paintFloatingParticles(Canvas canvas, double w, double h,
      {required bool isHeart}) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < 8; i++) {
      final phase = (progress + i * 0.125) % 1.0;
      final x = w * (((i * 37 + 15) % 88 + 6) / 100.0) +
          math.sin(phase * math.pi * 2 + i) * 6;
      final y = h * (0.92 - phase * 0.78);
      final alpha = math.sin(phase * math.pi) * (isHeart ? 0.55 : 0.65);
      paint.color = (isHeart ? glowColor : Colors.white)
          .withValues(alpha: alpha.clamp(0.0, 1.0));
      final r = isHeart ? 2.4 + (i % 2) * 1.0 : 1.6 + (i % 3) * 0.9;
      if (isHeart) {
        _drawMiniHeart(canvas, Offset(x, y), r * 1.4, paint);
      } else {
        canvas.drawCircle(Offset(x, y), r, paint);
      }
    }
  }

  void _drawMiniHeart(Canvas canvas, Offset c, double s, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy + s * 0.35)
      ..cubicTo(
          c.dx - s, c.dy - s * 0.35, c.dx - s * 0.45, c.dy - s, c.dx, c.dy - s * 0.35)
      ..cubicTo(
          c.dx + s * 0.45, c.dy - s, c.dx + s, c.dy - s * 0.35, c.dx, c.dy + s * 0.35);
    canvas.drawPath(path, paint);
  }

  void _paintMusicPulse(Canvas canvas, double w, double h) {
    final pulse = 0.5 + 0.5 * math.sin(progress * math.pi * 4);
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = glowColor.withValues(alpha: 0.14 + 0.20 * pulse);
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.48),
      w * (0.24 + 0.08 * pulse),
      ringPaint,
    );
    _paintFloatingParticles(canvas, w, h, isHeart: false);
  }

  void _paintGoldenShimmer(Canvas canvas, double w, double h) {
    final sweepX = -w * 0.3 + progress * w * 1.6;
    final shimmerPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.transparent,
          glowColor.withValues(alpha: 0.14),
          Colors.transparent,
        ],
      ).createShader(Rect.fromLTWH(sweepX, 0, w * 0.55, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), shimmerPaint);
  }

  @override
  bool shouldRepaint(covariant _VaultCoverEffectPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
