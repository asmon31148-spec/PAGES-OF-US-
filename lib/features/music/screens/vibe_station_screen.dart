import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/services/youtube_music_service.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import 'now_playing_screen.dart';

/// Full-screen themed radio / station / mix browser.
class VibeStationScreen extends StatelessWidget {
  final String title;
  final String subtitle;
  final String query;
  final AudioProvider audioProvider;

  const VibeStationScreen({
    super.key,
    required this.title,
    required this.subtitle,
    required this.query,
    required this.audioProvider,
  });

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final palette = themeProv.currentPalette;
    final isDark = themeProv.isDark;

    return Scaffold(
      backgroundColor: palette.canvasBackground,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: palette.flatSurfaceColor(isDark),
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              color: palette.primaryText,
                            ),
                          ),
                          Text(
                            subtitle,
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
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<YoutubeTrack>>(
                  future: audioProvider.fetchCategoryTracks(query),
                  builder: (ctx, snap) {
                    if (snap.connectionState == ConnectionState.waiting) {
                      return Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircularProgressIndicator(
                              color: palette.accentColor,
                              strokeWidth: 2.5,
                            ),
                            const SizedBox(height: 14),
                            Text(
                              'Curating $title...',
                              style: TextStyle(
                                color: palette.secondaryText,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    final tracks = snap.data ?? const <YoutubeTrack>[];
                    if (tracks.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            'No tracks found for "$title". Please try again in a moment.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: palette.secondaryText,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                      );
                    }

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${tracks.length} tracks curated for you',
                                  style: TextStyle(
                                    color: palette.secondaryText,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                              ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: palette.onAccentText,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () =>
                                    audioProvider.playCategoryTrack(tracks, 0),
                                icon: const Icon(Icons.play_arrow_rounded, size: 18),
                                label: const Text(
                                  'Play All',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: palette.primaryText,
                                  side: BorderSide(
                                    color: palette.crispBorderColor(isDark),
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 9,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () {
                                  audioProvider.queueCategoryTracks(tracks);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Queued ${tracks.length} songs from $title ✨',
                                      ),
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.queue_music_rounded, size: 17),
                                label: const Text(
                                  'Queue',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          color: palette.crispBorderColor(isDark),
                          height: 1,
                        ),
                        Expanded(
                          child: ListView.separated(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            itemCount: tracks.length,
                            separatorBuilder: (_, __) => Divider(
                              color: palette
                                  .crispBorderColor(isDark)
                                  .withValues(alpha: 0.45),
                              height: 1,
                              indent: 72,
                            ),
                            itemBuilder: (_, idx) {
                              final t = tracks[idx];
                              return ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 4,
                                ),
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: t.thumbnailUrl.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: t.thumbnailUrl,
                                          width: 50,
                                          height: 50,
                                          memCacheWidth: 150,
                                          fadeInDuration: Duration.zero,
                                          fadeOutDuration: Duration.zero,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) => Container(
                                            width: 50,
                                            height: 50,
                                            color: palette.flatSurfaceColor(isDark),
                                            child: Icon(
                                              Icons.music_note_rounded,
                                              color: palette.accentColor,
                                            ),
                                          ),
                                        )
                                      : Container(
                                          width: 50,
                                          height: 50,
                                          color: palette.flatSurfaceColor(isDark),
                                          child: Icon(
                                            Icons.music_note_rounded,
                                            color: palette.accentColor,
                                          ),
                                        ),
                                ),
                                title: Text(
                                  t.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.primaryText,
                                  ),
                                ),
                                subtitle: Text(
                                  t.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: palette.secondaryText,
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.play_circle_fill_rounded,
                                  color: palette.accentColor,
                                  size: 28,
                                ),
                                onTap: () =>
                                    audioProvider.playCategoryTrack(tracks, idx),
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              ListenableBuilder(
                listenable: audioProvider,
                builder: (ctx, _) {
                  if (audioProvider.songs.isEmpty ||
                      audioProvider.currentSong.id == 'empty') {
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
              ),
            ],
          ),
        ),
      ),
    );
  }
}
