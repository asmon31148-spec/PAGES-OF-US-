import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/services/voice_playback_service.dart';
import '../../../core/widgets/full_screen_video_player.dart';
import '../../../data/models/memory_item.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';

/// Reusable Apple iOS 26 Liquid Glass Memory Card.
/// Fulfills Part B specifications:
/// - Full-bleed media with rounded 24px corners
/// - Zero thick outer frames or picture-frame borders
/// - Faint 0.5px specular edge catching light top-left
/// - Soft translucent glass strip at bottom with 14 sigma blur
/// - Warm, low-opacity ambient drop shadow (no dark box)
/// - Reusable across Memories, Vault, and Stage screens
class GlassMemoryCard extends StatelessWidget {
  final MemoryItem memory;
  final bool isDark;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onComment;
  final int commentCount;
  final double radius;
  final double? aspectRatio;

  const GlassMemoryCard({
    super.key,
    required this.memory,
    required this.isDark,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onComment,
    this.commentCount = 0,
    this.radius = 24.0,
    this.aspectRatio,
  });

  String _getVideoThumbnail(String url) {
    if (url.contains('cloudinary.com') && url.contains('/upload/')) {
      final extIdx = url.lastIndexOf('.');
      final baseUrl = extIdx != -1 ? url.substring(0, extIdx) : url;
      return baseUrl.replaceFirst('/upload/', '/upload/so_0,w_600,c_fill,q_auto,f_jpg/') + '.jpg';
    }
    return '';
  }

  void _openLightbox(BuildContext context, String url, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(title.isNotEmpty ? title : 'Preserved Moment', style: const TextStyle(fontSize: 16)),
          ),
          body: Center(
            child: InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: 1200,
                fit: BoxFit.contain,
                placeholder: (_, __) => const Center(
                  child: CircularProgressIndicator(color: AppColors.terra, strokeWidth: 2),
                ),
                errorWidget: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54, size: 48),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videoThumb = (memory.coverUrl != null && memory.coverUrl!.isNotEmpty)
        ? memory.coverUrl!
        : _getVideoThumbnail(memory.mediaUrl);
    final isVideo = memory.mediaType == 'video';
    final isAudio = memory.mediaType == 'audio';
    final isPhoto = memory.mediaType == 'photo' || (!isVideo && !isAudio);

    final palette = context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);
    final stitched = palette.useStitchedBorder;

    Widget content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: palette.crispBorderColor(isDark).withValues(alpha: stitched ? 0.42 : 1.0),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.34 : 0.08),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - 1.0).clamp(0.0, 999.0)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Full-Bleed Media Surface (zero frame, fills entire card)
            if (isPhoto && memory.mediaUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: memory.mediaUrl,
                memCacheWidth: 600,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  color: isDark ? const Color(0xFF141722) : const Color(0xFFFAF7F2),
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.terra)),
                ),
                errorWidget: (_, __, ___) => Container(
                  color: isDark ? const Color(0xFF141722) : const Color(0xFFFAF7F2),
                  child: Icon(
                    Icons.broken_image,
                    size: 28,
                    color: isDark ? Colors.white38 : Colors.black26,
                  ),
                ),
              )
            else if (isVideo && memory.mediaUrl.isNotEmpty)
              Stack(
                fit: StackFit.expand,
                children: [
                  if (videoThumb.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: videoThumb,
                      memCacheWidth: 600,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: Colors.black26),
                      errorWidget: (_, __, ___) => Container(color: Colors.black26),
                    )
                  else
                    Container(
                      color: isDark ? const Color(0xFF1A1C24) : const Color(0xFFEDE8E0),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.movie_filter_rounded,
                        size: 36,
                        color: isDark ? Colors.white54 : Colors.black38,
                      ),
                    ),
                  // Ambient dark tint for video
                  Container(color: Colors.black.withOpacity(0.25)),
                  // Centered sleek play glass pip
                  Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.52),
                        border: Border.all(color: Colors.white.withOpacity(0.60), width: 1.0),
                      ),
                      child: const Center(
                        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                ],
              )
            else
              // Rich Audio / Voice Whisper cover canvas (custom photo cover or illustrated vinyl/soundwave art)
              AnimatedBuilder(
                animation: VoicePlaybackService.instance,
                builder: (context, _) {
                  final service = VoicePlaybackService.instance;
                  final isThisPlaying = service.activeId == memory.id && service.isPlaying;
                  final isThisPaused = service.activeId == memory.id && service.isPaused;
                  final isThisBuffering = service.activeId == memory.id && service.isBuffering;

                  ThemePalette? palette;
                  try {
                    palette = context.watch<ThemeProvider>().currentPalette;
                  } catch (_) {}

                  final hasCover = memory.coverUrl != null && memory.coverUrl!.isNotEmpty;
                  final g0 = palette?.gradientColors.isNotEmpty == true
                      ? palette!.gradientColors.first
                      : const Color(0xFFB46578);
                  final g1 = palette != null && palette.gradientColors.length > 1
                      ? palette.gradientColors[1]
                      : const Color(0xFF4F5D75);
                  final accent = palette?.accentColor ?? AppColors.terra;

                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      if (hasCover)
                        CachedNetworkImage(
                          imageUrl: memory.coverUrl!,
                          memCacheWidth: 600,
                          fit: BoxFit.cover,
                          placeholder: (_, __) => Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  Color.lerp(const Color(0xFF1A151E), g0, 0.35)!,
                                  Color.lerp(const Color(0xFF11131B), g1, 0.25)!,
                                ],
                              ),
                            ),
                          ),
                          errorWidget: (_, __, ___) => _AudioCoverArtwork(
                            seed: memory.id.hashCode,
                            primaryColor: g0,
                            secondaryColor: g1,
                            accentColor: accent,
                            isPlaying: isThisPlaying,
                          ),
                        )
                      else
                        _AudioCoverArtwork(
                          seed: memory.id.hashCode,
                          primaryColor: g0,
                          secondaryColor: g1,
                          accentColor: accent,
                          isPlaying: isThisPlaying,
                        ),

                      // Subtle atmospheric vignette so Play control and bottom title strip stay crisp
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: hasCover ? 0.18 : 0.08),
                              Colors.black.withValues(alpha: hasCover ? 0.32 : 0.16),
                              Colors.black.withValues(alpha: hasCover ? 0.56 : 0.42),
                            ],
                          ),
                        ),
                      ),

                      // Centered frosted play/pause medallion + status caption
                      Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              width: isThisPlaying ? 56 : 52,
                              height: isThisPlaying ? 56 : 52,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isThisPlaying
                                    ? accent.withValues(alpha: 0.92)
                                    : Colors.black.withValues(alpha: 0.46),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: isThisPlaying ? 0.85 : 0.52),
                                  width: 1.4,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: (isThisPlaying ? accent : Colors.black).withValues(alpha: 0.38),
                                    blurRadius: isThisPlaying ? 20 : 12,
                                    spreadRadius: isThisPlaying ? 2 : 0,
                                  ),
                                ],
                              ),
                              child: Center(
                                child: isThisBuffering
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                      )
                                    : Icon(
                                        isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                        size: 30,
                                        color: Colors.white,
                                      ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.42),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.22),
                                  width: 0.8,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    isThisPlaying ? Icons.graphic_eq_rounded : Icons.headphones_rounded,
                                    size: 11,
                                    color: Colors.white.withValues(alpha: 0.92),
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    isThisPlaying
                                        ? 'Playing'
                                        : (isThisPaused ? 'Paused' : 'Voice Note'),
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 0.3,
                                      color: Colors.white.withValues(alpha: 0.94),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),

            // 2. Top-Right Quick Actions (Comments + Edit/Delete menu)
            if (onComment != null || (memory.isMine && (onEdit != null || onDelete != null)))
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onComment != null)
                      GestureDetector(
                        onTap: onComment,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.58),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chat_bubble_outline_rounded, size: 12, color: Colors.white),
                              if (commentCount > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '$commentCount',
                                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (memory.isMine && (onEdit != null || onDelete != null)) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.58),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                        ),
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          iconSize: 16,
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                          onSelected: (val) {
                            if (val == 'edit') onEdit?.call();
                            if (val == 'delete') onDelete?.call();
                          },
                          itemBuilder: (_) => [
                            if (onEdit != null)
                              const PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 17),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                            if (onDelete != null)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                                    SizedBox(width: 8),
                                    Text('Delete', style: TextStyle(color: Colors.redAccent)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // 3. Smooth Editorial Gradient Scrim & Serif Caption Overlay
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular((radius - 0.5).clamp(0.0, 999.0)),
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(13, 28, 13, 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.45),
                        Colors.black.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                memory.title.isNotEmpty ? memory.title : 'Preserved Moment',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Clean pill media type badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: ShapeDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                memory.mediaType.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          memory.createdAt.split('T').first,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.85),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    if (stitched) {
      content = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: palette.crispBorderColor(isDark).withValues(alpha: 0.78),
          radius: radius,
        ),
        child: content,
      );
    }

    if (aspectRatio != null) {
      content = AspectRatio(aspectRatio: aspectRatio!, child: content);
    }

    return TactileTap(
      onTap: () {
        if (onTap != null) {
          onTap!();
        } else if (isAudio) {
          final audioUrl = (memory.voiceUrl != null && memory.voiceUrl!.trim().isNotEmpty)
              ? memory.voiceUrl!.trim()
              : memory.mediaUrl.trim();
          if (audioUrl.isNotEmpty) {
            VoicePlaybackService.instance.togglePlay(
              id: memory.id,
              url: audioUrl,
            );
          }
        } else if (isPhoto && memory.mediaUrl.isNotEmpty) {
          _openLightbox(context, memory.mediaUrl, memory.title);
        } else if (isVideo && memory.mediaUrl.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenVideoPlayer(
                videoUrl: memory.mediaUrl,
                videoParts: memory.mediaParts,
                title: memory.title.isNotEmpty ? memory.title : 'Our Memory',
                subtitle: memory.caption.isNotEmpty ? memory.caption : 'Preserved Moment',
              ),
            ),
          );
        }
      },
      child: content,
    );
  }
}

/// Bespoke illustrated vinyl-and-soundwave cover artwork rendered for voice memories
/// when no custom cover photo was attached.
class _AudioCoverArtwork extends StatelessWidget {
  final int seed;
  final Color primaryColor;
  final Color secondaryColor;
  final Color accentColor;
  final bool isPlaying;

  const _AudioCoverArtwork({
    required this.seed,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.isPlaying,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          'assets/voice_cover_hero.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) {
            final shift = (seed.abs() % 3) * 0.14;
            final top = Color.lerp(const Color(0xFF422C3A), primaryColor, 0.45 + shift)!;
            final mid = Color.lerp(const Color(0xFF2B2D3E), secondaryColor, 0.35)!;
            final deep = Color.lerp(const Color(0xFF1F1D28), accentColor, 0.24)!;
            return DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [top, mid, deep],
                ),
              ),
              child: CustomPaint(
                painter: _AudioVinylWaveformPainter(
                  seed: seed,
                  accentColor: accentColor,
                  secondaryColor: secondaryColor,
                  isPlaying: isPlaying,
                ),
              ),
            );
          },
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                primaryColor.withValues(alpha: 0.08),
                Colors.transparent,
                Colors.black.withValues(alpha: 0.22),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AudioVinylWaveformPainter extends CustomPainter {
  final int seed;
  final Color accentColor;
  final Color secondaryColor;
  final bool isPlaying;

  const _AudioVinylWaveformPainter({
    required this.seed,
    required this.accentColor,
    required this.secondaryColor,
    required this.isPlaying,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.5, size.height * 0.44);
    final maxR = math.min(size.width, size.height) * 0.54;

    // Ambient warm core halo behind play button
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          accentColor.withValues(alpha: isPlaying ? 0.36 : 0.24),
          secondaryColor.withValues(alpha: 0.10),
          Colors.transparent,
        ],
        stops: const [0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: maxR * 1.15));
    canvas.drawCircle(center, maxR * 1.15, haloPaint);

    // Subtle concentric vinyl record grooves
    final groovePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    for (var i = 1; i <= 5; i++) {
      final r = maxR * (0.36 + i * 0.12);
      groovePaint.color = Colors.white.withValues(alpha: i.isEven ? 0.09 : 0.05);
      canvas.drawCircle(center, r, groovePaint);
    }

    // Harmonic soundwave equalizer bars spanning behind center medallion
    final barPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6;
    const barCount = 19;
    final spanWidth = size.width * 0.72;
    final startX = (size.width - spanWidth) / 2;
    final step = spanWidth / (barCount - 1);
    final rng = math.Random(seed);

    for (var i = 0; i < barCount; i++) {
      final t = (i / (barCount - 1)) * 2 - 1; // -1..1
      final bell = math.exp(-t * t * 2.4);
      final h = (8.0 + rng.nextDouble() * 24.0) * bell * (isPlaying ? 1.18 : 0.92);
      final x = startX + i * step;
      barPaint.color = (i.isEven ? accentColor : Colors.white)
          .withValues(alpha: (0.14 + 0.18 * bell).clamp(0.08, 0.38));
      canvas.drawLine(
        Offset(x, center.dy - h * 0.5),
        Offset(x, center.dy + h * 0.5),
        barPaint,
      );
    }

    // Fine starlight sparkles
    final starPaint = Paint()..color = Colors.white.withValues(alpha: 0.24);
    for (var s = 0; s < 10; s++) {
      final sx = rng.nextDouble() * size.width;
      final sy = rng.nextDouble() * (size.height * 0.72);
      canvas.drawCircle(Offset(sx, sy), s % 3 == 0 ? 1.3 : 0.85, starPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AudioVinylWaveformPainter oldDelegate) =>
      oldDelegate.seed != seed ||
      oldDelegate.accentColor != accentColor ||
      oldDelegate.secondaryColor != secondaryColor ||
      oldDelegate.isPlaying != isPlaying;
}
