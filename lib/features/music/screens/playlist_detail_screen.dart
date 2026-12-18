import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../models/music_models.dart';
import '../widgets/youtube_music_search_sheet.dart';
import '../widgets/glass/glass_card.dart';
import '../widgets/glass/glass_button.dart';
import '../widgets/glass/glass_mini_player.dart';
import '../widgets/glass/glass_sheet.dart';
import 'add_song_screen.dart';

/// Apple iOS 26 Liquid Glass Playlist Detail View
class PlaylistDetailScreen extends StatelessWidget {
  final PlaylistItem playlist;

  const PlaylistDetailScreen({super.key, required this.playlist});

  @override
  Widget build(BuildContext context) {
    final audioProvider = context.watch<AudioProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final allSongs = audioProvider.songs;

    // Reactively resolve current playlist state from provider
    final currentPlaylist = audioProvider.playlists.firstWhere(
      (p) => p.id == playlist.id,
      orElse: () => playlist,
    );

    // Resolve playlist tracks maintaining playlist sequence
    final playlistSongs = <SongItem>[];
    for (final sid in currentPlaylist.songIds) {
      final matches = allSongs.where((s) => s.id == sid || (s.youtubeId != null && s.youtubeId == sid));
      if (matches.isNotEmpty) {
        playlistSongs.add(matches.first);
      }
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: palette.canvasBackground,
        systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: palette.canvasBackground,
        bottomNavigationBar: const SafeArea(
          top: false,
          child: GlassMiniPlayer(),
        ),
        body: SharedLivingThemeBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // 1. Top Header
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  child: Row(
                    children: [
                      GlassButton(
                        onTap: () => Navigator.pop(context),
                        width: 40,
                        height: 40,
                        isCircle: true,
                        child: Center(
                          child: Icon(Icons.arrow_back_rounded, color: palette.primaryText, size: 20),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          currentPlaylist.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.bold,
                            color: palette.primaryText,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GlassButton(
                        onTap: () => _openAddSongScreen(context, currentPlaylist),
                        width: 40,
                        height: 40,
                        isCircle: true,
                        tintColor: palette.accentColor.withValues(alpha: 0.16),
                        borderColor: palette.accentColor.withValues(alpha: 0.5),
                        child: Center(
                          child: Icon(Icons.add_rounded, color: palette.accentColor, size: 22),
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Main Scrollable Content
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Column(
                      children: [
                        // Playlist Hero Glass Card
                        GlassCard(
                          enableBlur: false,
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              Container(
                                width: 90,
                                height: 90,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(24),
                                  gradient: LinearGradient(
                                    colors: [
                                      currentPlaylist.coverColor.withOpacity(0.7),
                                      currentPlaylist.coverColor.withOpacity(0.3),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: currentPlaylist.coverColor.withOpacity(0.35),
                                      blurRadius: 20,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Icon(Icons.music_note_rounded, size: 44, color: currentPlaylist.coverColor),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                currentPlaylist.title,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primaryText,
                                  letterSpacing: -0.4,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${playlistSongs.length} ${playlistSongs.length == 1 ? "track" : "tracks"} · Playlist',
                                style: TextStyle(fontSize: 12, color: palette.secondaryText),
                              ),
                              const SizedBox(height: 18),

                              // Action Buttons: Play All & Queue
                              Row(
                                children: [
                                  Expanded(
                                    child: GlassButton(
                                      onTap: () {
                                        if (playlistSongs.isNotEmpty) {
                                          audioProvider.playPlaylist(currentPlaylist);
                                        }
                                      },
                                      tintColor: palette.resolvedPrimaryButtonBg,
                                      borderColor: palette.resolvedPrimaryButtonBg,
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.play_arrow_rounded,
                                            color: ThemePalette.contrastTextOn(palette.resolvedPrimaryButtonBg),
                                            size: 20,
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Play All',
                                            style: TextStyle(
                                              color: ThemePalette.contrastTextOn(palette.resolvedPrimaryButtonBg),
                                              fontSize: 13,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: GlassButton(
                                      onTap: () {
                                        if (playlistSongs.isNotEmpty) {
                                          audioProvider.queuePlaylist(currentPlaylist);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Queued "${currentPlaylist.title}" ✦'),
                                              duration: const Duration(seconds: 2),
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                      },
                                      padding: const EdgeInsets.symmetric(vertical: 10),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(Icons.playlist_add_rounded, color: palette.accentColor, size: 18),
                                          const SizedBox(width: 6),
                                          Text(
                                            'Queue',
                                            style: TextStyle(color: palette.primaryText, fontSize: 13, fontWeight: FontWeight.bold),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Section Header: Songs
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Tracks',
                              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: palette.primaryText),
                            ),
                            Text(
                              'Swipe to remove',
                              style: TextStyle(fontSize: 11, color: palette.secondaryText),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Songs list
                        if (playlistSongs.isEmpty)
                          GlassCard(
                            enableBlur: false,
                            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.music_off_outlined, color: palette.secondaryText.withValues(alpha: 0.4), size: 36),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No songs in this playlist',
                                    style: TextStyle(color: palette.primaryText, fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Search and add your favorite tracks to build this playlist together.',
                                    style: TextStyle(color: palette.secondaryText, fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 14),
                                  GlassButton(
                                    onTap: () => _openAddSongScreen(context, currentPlaylist),
                                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.add_rounded, size: 16, color: palette.accentColor),
                                        const SizedBox(width: 6),
                                        Text('Add Songs', style: TextStyle(color: palette.primaryText, fontSize: 12, fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: playlistSongs.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (ctx, i) {
                              final song = playlistSongs[i];
                              final isCurrent = audioProvider.currentSong.id == song.id;

                              return Dismissible(
                                key: ValueKey('${currentPlaylist.id}_${song.id}_$i'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF87171),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 22),
                                ),
                                onDismissed: (_) {
                                  HapticFeedback.mediumImpact();
                                  audioProvider.removeSongFromPlaylist(currentPlaylist.id, song.id);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Removed "${song.title}" from ${currentPlaylist.title}'),
                                      duration: const Duration(seconds: 1),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    audioProvider.playSongFromPlaylist(currentPlaylist, i);
                                  },
                                  child: GlassCard(
                                    enableBlur: false,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    borderColor: isCurrent ? palette.accentColor.withValues(alpha: 0.7) : null,
                                    tintColor: isCurrent ? palette.accentColor.withValues(alpha: 0.12) : null,
                                    child: Row(
                                      children: [
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(10),
                                          child: song.thumbnailUrl != null && song.thumbnailUrl!.isNotEmpty
                                              ? CachedNetworkImage(
                                                  imageUrl: song.thumbnailUrl!,
                                                  width: 44,
                                                  height: 44,
                                                  memCacheWidth: 140,
                                                  fadeInDuration: Duration.zero,
                                                  fadeOutDuration: Duration.zero,
                                                  fit: BoxFit.cover,
                                                  errorWidget: (_, __, ___) => Container(
                                                    width: 44,
                                                    height: 44,
                                                    color: song.coverColor,
                                                    child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                                                  ),
                                                )
                                              : Container(
                                                  width: 44,
                                                  height: 44,
                                                  color: song.coverColor,
                                                  child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                                                ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                song.title,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: isCurrent ? palette.accentColor : palette.primaryText,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${song.artist} · ${song.durationFormatted}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 11.5, color: palette.secondaryText),
                                              ),
                                            ],
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(Icons.remove_circle_outline_rounded, color: palette.secondaryText.withValues(alpha: 0.6), size: 20),
                                          onPressed: () {
                                            HapticFeedback.lightImpact();
                                            audioProvider.removeSongFromPlaylist(currentPlaylist.id, song.id);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Removed "${song.title}" from ${currentPlaylist.title}'),
                                                duration: const Duration(seconds: 1),
                                                behavior: SnackBarBehavior.floating,
                                              ),
                                            );
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),

                        const SizedBox(height: 28),

                        // Delete playlist button
                        GlassButton(
                          onTap: () {
                            HapticFeedback.mediumImpact();
                            audioProvider.deletePlaylist(currentPlaylist.id);
                            Navigator.pop(context);
                          },
                          tintColor: Colors.red.withOpacity(0.12),
                          borderColor: const Color(0xFFF87171).withOpacity(0.4),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          child: const Center(
                            child: Text(
                              'Delete Playlist',
                              style: TextStyle(
                                color: Color(0xFFF87171),
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 80),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _openAddSongScreen(BuildContext context, PlaylistItem currentPlaylist) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            AddSongScreen(playlist: currentPlaylist),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return SlideTransition(
            position: animation.drive(
              Tween(begin: const Offset(0.0, 1.0), end: Offset.zero)
                  .chain(CurveTween(curve: Curves.easeOutCubic)),
            ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 280),
      ),
    );
  }

  void _showAddSongToPlaylistDialog(BuildContext context, AudioProvider provider, PlaylistItem currentPlaylist) {
    final availableSongs = provider.songs
        .where((s) => !currentPlaylist.songIds.contains(s.id) && (s.youtubeId == null || !currentPlaylist.songIds.contains(s.youtubeId)))
        .toList();

    final palette = context.read<ThemeProvider>().currentPalette;
    GlassSheet.show(
      context,
      title: 'Add to ${currentPlaylist.title}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Search & Discover button
          GlassButton(
            onTap: () {
              Navigator.pop(context);
              YoutubeMusicSearchSheet.show(context);
            },
            tintColor: palette.accentColor.withValues(alpha: 0.16),
            borderColor: palette.accentColor.withValues(alpha: 0.5),
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.search_rounded, size: 18, color: palette.accentColor),
                const SizedBox(width: 8),
                Text(
                  'Search & Discover Songs',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold, color: palette.primaryText),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'FROM YOUR LIBRARY',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.8, color: palette.secondaryText),
          ),
          const SizedBox(height: 8),
          availableSongs.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: Text(
                      'All library songs are already in this playlist ✦',
                      style: TextStyle(color: palette.secondaryText, fontSize: 13),
                    ),
                  ),
                )
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: availableSongs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (_, i) {
                    final song = availableSongs[i];
                    return GlassCard(
                      enableBlur: false,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: song.thumbnailUrl != null && song.thumbnailUrl!.isNotEmpty
                                ? CachedNetworkImage(
                                    imageUrl: song.thumbnailUrl!,
                                    width: 38,
                                    height: 38,
                                    memCacheWidth: 120,
                                    fadeInDuration: Duration.zero,
                                    fadeOutDuration: Duration.zero,
                                    fit: BoxFit.cover,
                                    errorWidget: (_, __, ___) => Container(
                                      width: 38,
                                      height: 38,
                                      color: song.coverColor,
                                      child: const Icon(Icons.music_note, color: Colors.black87, size: 18),
                                    ),
                                  )
                                : Container(
                                    width: 38,
                                    height: 38,
                                    color: song.coverColor,
                                    child: const Icon(Icons.music_note, color: Colors.black87, size: 18),
                                  ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: palette.primaryText, fontSize: 13, fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: palette.secondaryText, fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.add_circle_outline_rounded, color: palette.accentColor, size: 22),
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              provider.addSongToPlaylist(currentPlaylist.id, song.id);
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Added "${song.title}" to ${currentPlaylist.title} ✦'),
                                  duration: const Duration(seconds: 2),
                                  behavior: SnackBarBehavior.floating,
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }
}
