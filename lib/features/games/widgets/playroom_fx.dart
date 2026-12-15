import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/theme_provider.dart';
import '../solo/solo_stats_service.dart';

enum PlayroomChime { flip, combo, alarm, match }

/// Synthesizes tiny in-memory PCM WAV chimes for tactile game feedback
/// without bundling extra audio assets or touching music playback.
class PlayroomAudioFx {
  static final AudioPlayer _sfxPlayer = AudioPlayer()
    ..setPlayerMode(PlayerMode.lowLatency);
  static final Map<PlayroomChime, Uint8List> _cache = {};

  static Future<void> play(PlayroomChime chime) async {
    if (!SoloStatsService.soundEnabled.value) return;
    try {
      final bytes = _cache.putIfAbsent(chime, () => _buildWav(chime));
      await _sfxPlayer.setVolume(0.32);
      await _sfxPlayer.play(BytesSource(bytes));
    } catch (_) {
      // Fallback safely on platforms/tests without audio plugin
    }
  }

  static Uint8List _buildWav(PlayroomChime chime) {
    const sampleRate = 22050;
    final notes = switch (chime) {
      PlayroomChime.flip => [(523.25, 65), (659.25, 70)],
      PlayroomChime.combo => [(587.33, 60), (783.99, 65), (1046.50, 95)],
      PlayroomChime.alarm => [(392.00, 75), (311.13, 95)],
      PlayroomChime.match => [(659.25, 70), (783.99, 70), (987.77, 110)],
    };

    var totalSamples = 0;
    for (final n in notes) {
      totalSamples += (sampleRate * n.$2 / 1000).round();
    }

    final dataSize = totalSamples * 2;
    final buffer = ByteData(44 + dataSize);

    // RIFF header
    void writeStr(int offset, String s) {
      for (var i = 0; i < s.length; i++) {
        buffer.setUint8(offset + i, s.codeUnitAt(i));
      }
    }

    writeStr(0, 'RIFF');
    buffer.setUint32(4, 36 + dataSize, Endian.little);
    writeStr(8, 'WAVE');
    writeStr(12, 'fmt ');
    buffer.setUint32(16, 16, Endian.little); // PCM chunk size
    buffer.setUint16(20, 1, Endian.little); // PCM format
    buffer.setUint16(22, 1, Endian.little); // Mono
    buffer.setUint32(24, sampleRate, Endian.little);
    buffer.setUint32(28, sampleRate * 2, Endian.little);
    buffer.setUint16(32, 2, Endian.little);
    buffer.setUint16(34, 16, Endian.little);
    writeStr(36, 'data');
    buffer.setUint32(40, dataSize, Endian.little);

    var cursor = 44;
    for (final n in notes) {
      final freq = n.$1;
      final count = (sampleRate * n.$2 / 1000).round();
      for (var i = 0; i < count; i++) {
        final t = i / sampleRate;
        final env = math.sin(math.pi * (i / count));
        final val = (math.sin(2 * math.pi * freq * t) * env * 14000).round();
        buffer.setInt16(cursor, val.clamp(-32767, 32767), Endian.little);
        cursor += 2;
      }
    }
    return buffer.buffer.asUint8List();
  }
}

/// Lightweight radial particle burst for board captures, combos, and matches.
class PlayroomParticleBurst extends StatefulWidget {
  final Color color;
  final Offset normalizedCenter; // (0..1, 0..1)
  final int triggerKey;

  const PlayroomParticleBurst({
    super.key,
    required this.color,
    required this.normalizedCenter,
    required this.triggerKey,
  });

  @override
  State<PlayroomParticleBurst> createState() => _PlayroomParticleBurstState();
}

class _PlayroomParticleBurstState extends State<PlayroomParticleBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );

  @override
  void didUpdateWidget(covariant PlayroomParticleBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.triggerKey != oldWidget.triggerKey && widget.triggerKey > 0) {
      if (!SoloStatsService.reducedMotion.value &&
          SoloStatsService.graphicsQuality.value !=
              PlayroomGraphicsQuality.batterySaver) {
        _ctrl.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) {
          if (_ctrl.value == 0 || _ctrl.isCompleted) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _BurstPainter(
              progress: _ctrl.value,
              color: widget.color,
              center: widget.normalizedCenter,
              count: SoloStatsService.graphicsQuality.value ==
                      PlayroomGraphicsQuality.high
                  ? 18
                  : 12,
            ),
          );
        },
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Offset center;
  final int count;

  _BurstPainter({
    required this.progress,
    required this.color,
    required this.center,
    required this.count,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(center.dx * size.width, center.dy * size.height);
    final maxR = math.min(size.width, size.height) * 0.24;
    final radius = Curves.easeOutCubic.transform(progress) * maxR;
    final alpha = (1.0 - progress).clamp(0.0, 1.0);

    final ringPaint = Paint()
      ..color = color.withValues(alpha: alpha * 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2 * (1 - progress * 0.5);
    canvas.drawCircle(origin, radius * 0.72, ringPaint);

    final dotPaint = Paint()..color = color.withValues(alpha: alpha * 0.9);
    for (var i = 0; i < count; i++) {
      final angle = (2 * math.pi * i) / count;
      final p = Offset(
        origin.dx + math.cos(angle) * radius,
        origin.dy + math.sin(angle) * radius,
      );
      canvas.drawCircle(p, 3.0 * (1.0 - progress * 0.6), dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.center != center;
}

/// 5-second visual rules overview sheet with optional interactive tutorial launch.
class PlayroomRulesSheet extends StatelessWidget {
  final String gameId;
  final VoidCallback onStartTutorial;

  const PlayroomRulesSheet({
    super.key,
    required this.gameId,
    required this.onStartTutorial,
  });

  static Future<void> show(
    BuildContext context, {
    required String gameId,
    required VoidCallback onStartTutorial,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => PlayroomRulesSheet(
        gameId: gameId,
        onStartTutorial: onStartTutorial,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;

    final (title, bullets) = switch (gameId) {
      'heist' => (
          'Heist · Quick Rules',
          const [
            (Icons.masks_rounded, 'Thief Goal', 'Secretly hide the treasure, reach it, and escape back to EXIT (0) before turn 15.'),
            (Icons.flashlight_on_rounded, 'Guard Goal', 'Place 3 cameras, check rooms, and catch the Thief on the same room or door swap.'),
            (Icons.auto_awesome_rounded, 'Mansion Modifiers', 'Each floor plan has a public modifier: Secret Passage, Echo Corridor, or Camera Blind Spot.'),
          ],
        ),
      'mind_meld' => (
          'Mind Meld · Quick Rules',
          const [
            (Icons.psychology_rounded, 'Sync Goal', 'Both players lock a secret word for the same theme—match in as few attempts as possible.'),
            (Icons.lightbulb_outline_rounded, 'Clues & Streaks', 'Using a clue costs 2 pts; matching on Attempt 1 twice in a row earns +5 Perfect Sync.'),
            (Icons.favorite_rounded, 'Count It', 'In partner play, you can agree to count creative associations and teach your shared dictionary.'),
          ],
        ),
      _ => (
          'Territory Grid · Quick Rules',
          const [
            (Icons.grid_on_rounded, 'Encirclement', 'Bracket opponent cells in a straight line between your new cell and an existing friendly cell to flip them.'),
            (Icons.star_rounded, 'Treasures & Sprint', 'Golden ★ cells are worth 3× points. When ≤10 empty cells remain, Final Sprint doubles points (2×)!'),
            (Icons.shield_rounded, 'Specials (1 each)', 'Shield protects a cell from flips/bombs; Bomb clears 4 neighbors; Spy reveals top 3 opponent threats.'),
          ],
        ),
    };

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewPadding.bottom + 20,
      ),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: palette.crispBorderColor(isDark)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 19,
              fontWeight: FontWeight.bold,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 14),
          for (final b in bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: palette.accentColor.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(b.$1, size: 17, color: palette.accentColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.$2,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: palette.primaryText,
                          ),
                        ),
                        Text(
                          b.$3,
                          style: TextStyle(fontSize: 12, color: palette.secondaryText),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onStartTutorial();
                  },
                  child: const Text('Interactive Tutorial'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: palette.onAccentText,
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Got It'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
