import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/audio_provider.dart';
import '../screens/now_playing_screen.dart';

/// Shared floating rounded pill mini-player reused across Vibe Stations,
/// Artist profiles, and other pushed music screens for visual consistency.
class FloatingMusicMiniPlayer extends StatelessWidget {
  final AudioProvider audioProvider;
  final ThemePalette palette;
  final bool isDark;

  const FloatingMusicMiniPlayer({
    super.key,
    required this.audioProvider,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: audioProvider,
      builder: (ctx, _) {
        if (audioProvider.songs.isEmpty || audioProvider.currentSong.id == 'empty') {
          return const SizedBox.shrink();
        }
        final song = audioProvider.currentSong;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: () => Navigator.of(ctx).push(
                MaterialPageRoute(builder: (_) => const NowPlayingScreen()),
              ),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.flatSurfaceColor(isDark),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.crispBorderColor(isDark)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.42 : 0.14),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: song.thumbnailUrl != null && song.thumbnailUrl!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: song.thumbnailUrl!,
                              width: 42,
                              height: 42,
                              memCacheWidth: 120,
                              fadeInDuration: Duration.zero,
                              fadeOutDuration: Duration.zero,
                              fit: BoxFit.cover,
                              errorWidget: (_, __, ___) => Container(
                                width: 42,
                                height: 42,
                                color: song.coverColor,
                                child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                              ),
                            )
                          : Container(
                              width: 42,
                              height: 42,
                              color: song.coverColor,
                              child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            song.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: palette.primaryText,
                            ),
                          ),
                          Text(
                            song.artist,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              color: palette.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: audioProvider.toggleSongPlay,
                      icon: audioProvider.isSongBuffering
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: palette.accentColor,
                              ),
                            )
                          : Icon(
                              audioProvider.isSongPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                              color: palette.primaryText,
                              size: 28,
                            ),
                    ),
                    IconButton(
                      onPressed: () => audioProvider.nextSong(),
                      icon: Icon(
                        Icons.skip_next_rounded,
                        color: palette.primaryText,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
