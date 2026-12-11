import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../core/theme/models/theme_palette.dart';
import '../../../../providers/audio_provider.dart';
import '../../../../providers/theme_provider.dart';
import '../../../../widgets/editorial_ui.dart';
import '../../screens/now_playing_screen.dart';

/// Floating Theme-Aware Mini Player
class GlassMiniPlayer extends StatelessWidget {
  const GlassMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;

    if (audio.songs.isEmpty) return const SizedBox.shrink();
    final song = audio.currentSong;
    if (song.id == 'empty') return const SizedBox.shrink();

    final dur = audio.songDuration;
    final stitched = palette.useStitchedBorder;

    Widget bar = Container(
      decoration: BoxDecoration(
        color: palette.flatSurfaceColor(isDark),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: palette.crispBorderColor(isDark).withValues(alpha: stitched ? 0.45 : 1.0),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  Hero(
                    tag: 'album_art_${song.id}',
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: song.thumbnailUrl != null && song.thumbnailUrl!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: song.thumbnailUrl!,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                width: 44,
                                height: 44,
                                color: palette.accentColor,
                                child: Icon(Icons.music_note, color: palette.onAccentText, size: 22),
                              ),
                            )
                          : Container(
                              width: 44,
                              height: 44,
                              color: palette.accentColor,
                              child: Icon(Icons.music_note, color: palette.onAccentText, size: 22),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryText,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          song.artist,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TactileTap(
                    onTap: () => audio.toggleSongPlay(),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: palette.resolvedPrimaryButtonBg,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        audio.isSongPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: ThemePalette.contrastTextOn(palette.resolvedPrimaryButtonBg),
                        size: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TactileTap(
                    onTap: () => audio.nextSong(),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: palette.subtleFillColor(isDark),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.skip_next_rounded,
                        color: palette.primaryText,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ValueListenableBuilder<Duration>(
              valueListenable: audio.songPositionNotifier,
              builder: (context, livePos, _) {
                final progress = (dur.inMilliseconds > 0)
                    ? (livePos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                    : 0.0;
                return LinearProgressIndicator(
                  value: progress,
                  minHeight: 2.5,
                  backgroundColor: palette.mutedTrackColor(isDark),
                  valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
                );
              },
            ),
          ],
        ),
      ),
    );

    if (stitched) {
      bar = CustomPaint(
        foregroundPainter: StitchedBorderPainter(
          color: palette.crispBorderColor(isDark).withValues(alpha: 0.78),
          radius: 24,
        ),
        child: bar,
      );
    }

    return RepaintBoundary(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: TactileTap(
          onTap: () {
            HapticFeedback.lightImpact();
            Navigator.push(
              context,
              PageRouteBuilder(
                pageBuilder: (_, __, ___) => const NowPlayingScreen(),
                transitionsBuilder: (_, anim, __, child) => FadeTransition(opacity: anim, child: child),
              ),
            );
          },
          child: bar,
        ),
      ),
    );
  }
}
