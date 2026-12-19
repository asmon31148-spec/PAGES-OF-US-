import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/services/youtube_music_service.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import 'now_playing_screen.dart';

/// Dedicated Apple Music-style Artist Profile page with top songs, Play All, Shuffle,
/// and a persistent bottom mini-player bar.
class ArtistDetailScreen extends StatefulWidget {
  final String artistName;
  final String? initialCoverUrl;

  const ArtistDetailScreen({
    super.key,
    required this.artistName,
    this.initialCoverUrl,
  });

  @override
  State<ArtistDetailScreen> createState() => _ArtistDetailScreenState();
}

class _ArtistDetailScreenState extends State<ArtistDetailScreen> {
  late final String _cleanArtist;
  late Future<List<YoutubeTrack>> _tracksFuture;

  @override
  void initState() {
    super.initState();
    _cleanArtist = widget.artistName.split(RegExp(r'[,&•]')).first.trim();
    _tracksFuture = context.read<AudioProvider>().fetchCategoryTracks(
          '$_cleanArtist top songs',
        );
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final palette = themeProv.currentPalette;
    final isDark = themeProv.isDark;
    final audioProvider = context.read<AudioProvider>();
    final primaryBtnBg = palette.resolvedPrimaryButtonBg;
    final primaryBtnFg = ThemePalette.contrastTextOn(primaryBtnBg);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top bar
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 16, 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Text(
                        'ARTIST',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.4,
                          color: palette.accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(
                child: FutureBuilder<List<YoutubeTrack>>(
                  future: _tracksFuture,
                  builder: (ctx, snap) {
                    final tracks = snap.data ?? const <YoutubeTrack>[];
                    final heroCover = tracks.isNotEmpty && tracks.first.thumbnailUrl.isNotEmpty
                        ? tracks.first.thumbnailUrl
                        : (widget.initialCoverUrl ?? '');

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        // Artist hero header
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
                            child: Column(
                              children: [
                                Container(
                                  width: 132,
                                  height: 132,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: palette.flatSurfaceColor(isDark),
                                    border: Border.all(color: palette.accentColor.withValues(alpha: 0.45), width: 2),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.14),
                                        blurRadius: 20,
                                        offset: const Offset(0, 8),
                                      ),
                                    ],
                                  ),
                                  child: ClipOval(
                                    child: heroCover.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: heroCover,
                                            memCacheWidth: 320,
                                            fadeInDuration: Duration.zero,
                                            fadeOutDuration: Duration.zero,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) => Icon(
                                              Icons.person_rounded,
                                              size: 56,
                                              color: palette.accentColor,
                                            ),
                                          )
                                        : Icon(
                                            Icons.person_rounded,
                                            size: 56,
                                            color: palette.accentColor,
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  _cleanArtist.isNotEmpty ? _cleanArtist : widget.artistName,
                                  textAlign: TextAlign.center,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
                                    fontSize: 24,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                    color: palette.primaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  snap.connectionState == ConnectionState.waiting
                                      ? 'Loading top songs...'
                                      : '${tracks.length} top songs curated',
                                  style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
                                ),
                                if (tracks.isNotEmpty) ...[
                                  const SizedBox(height: 16),
                                  Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: primaryBtnBg,
                                          foregroundColor: primaryBtnFg,
                                          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
                                        ),
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          audioProvider.playCategoryTrack(tracks, 0);
                                        },
                                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                                        label: const Text('Play All', style: TextStyle(fontWeight: FontWeight.w700)),
                                      ),
                                      const SizedBox(width: 12),
                                      OutlinedButton.icon(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: palette.primaryText,
                                          side: BorderSide(color: palette.crispBorderColor(isDark)),
                                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                                        ),
                                        onPressed: () {
                                          HapticFeedback.lightImpact();
                                          final shuffled = List<YoutubeTrack>.from(tracks)..shuffle();
                                          audioProvider.playCategoryTrack(shuffled, 0);
                                        },
                                        icon: const Icon(Icons.shuffle_rounded, size: 18),
                                        label: const Text('Shuffle', style: TextStyle(fontWeight: FontWeight.w600)),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (snap.connectionState == ConnectionState.waiting)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: CircularProgressIndicator(color: palette.accentColor, strokeWidth: 2.4),
                            ),
                          )
                        else if (tracks.isEmpty)
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Center(
                              child: Text(
                                'No songs found for $_cleanArtist',
                                style: TextStyle(color: palette.secondaryText, fontSize: 13.5),
                              ),
                            ),
                          )
                        else
                          SliverList(
                            delegate: SliverChildBuilderDelegate(
                              (ctx, idx) {
                                final t = tracks[idx];
                                return ListTile(
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: t.thumbnailUrl.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: t.thumbnailUrl,
                                            width: 48,
                                            height: 48,
                                            memCacheWidth: 150,
                                            fadeInDuration: Duration.zero,
                                            fadeOutDuration: Duration.zero,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) => Container(
                                              width: 48,
                                              height: 48,
                                              color: palette.flatSurfaceColor(isDark),
                                              child: Icon(Icons.music_note_rounded, color: palette.accentColor),
                                            ),
                                          )
                                        : Container(
                                            width: 48,
                                            height: 48,
                                            color: palette.flatSurfaceColor(isDark),
                                            child: Icon(Icons.music_note_rounded, color: palette.accentColor),
                                          ),
                                  ),
                                  title: Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.primaryText,
                                    ),
                                  ),
                                  subtitle: Text(
                                    t.durationFormatted.isNotEmpty
                                        ? '${t.artist} • ${t.durationFormatted}'
                                        : t.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 12, color: palette.secondaryText),
                                  ),
                                  trailing: Icon(
                                    Icons.play_circle_fill_rounded,
                                    color: palette.accentColor,
                                    size: 28,
                                  ),
                                  onTap: () => audioProvider.playCategoryTrack(tracks, idx),
                                );
                              },
                              childCount: tracks.length,
                            ),
                          ),
                      ],
                    );
                  },
                ),
              ),
              // Persistent bottom mini-player bar
              ListenableBuilder(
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
                                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: palette.primaryText),
                                ),
                                Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 11, color: palette.secondaryText),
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
                                    child: CircularProgressIndicator(strokeWidth: 2, color: palette.accentColor),
                                  )
                                : Icon(
                                    audioProvider.isSongPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: palette.primaryText,
                                    size: 28,
                                  ),
                          ),
                          IconButton(
                            onPressed: () => audioProvider.nextSong(),
                            icon: Icon(Icons.skip_next_rounded, color: palette.primaryText, size: 26),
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
