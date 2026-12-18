import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../models/music_models.dart';
import '../widgets/glass/glass_card.dart';
import '../widgets/glass/glass_button.dart';
import '../widgets/youtube_music_search_sheet.dart';

/// Full-screen Add Song to Playlist screen matching the Music Sanctuary design language.
/// Fully scrollable history list, live filtering, and YouTube music search.
class AddSongScreen extends StatefulWidget {
  final PlaylistItem playlist;

  const AddSongScreen({
    super.key,
    required this.playlist,
  });

  @override
  State<AddSongScreen> createState() => _AddSongScreenState();
}

class _AddSongScreenState extends State<AddSongScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _filterQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = context.watch<AudioProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    // Resolve live playlist from provider so newly added songs update immediately
    final livePlaylist = audioProvider.playlists.firstWhere(
      (p) => p.id == widget.playlist.id,
      orElse: () => widget.playlist,
    );

    // Filter out songs that are already in the playlist
    final availableSongs = audioProvider.songs.where((s) {
      final isAlreadyIn = livePlaylist.songIds.contains(s.id) ||
          (s.youtubeId != null && livePlaylist.songIds.contains(s.youtubeId));
      if (isAlreadyIn) return false;

      if (_filterQuery.isEmpty) return true;
      final q = _filterQuery.toLowerCase();
      return s.title.toLowerCase().contains(q) || s.artist.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: palette.canvasBackground,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top App Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      GlassButton(
                        onTap: () => Navigator.pop(context),
                        width: 40,
                        height: 40,
                        isCircle: true,
                        child: Icon(Icons.arrow_back_ios_new_rounded, size: 18, color: palette.primaryText),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add to ${widget.playlist.title}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: palette.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Tap + to add songs to your playlist ✦',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.secondaryText,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // YouTube Music Discover Button
                      GlassButton(
                        onTap: () => YoutubeMusicSearchSheet.show(context),
                        width: 40,
                        height: 40,
                        isCircle: true,
                        tintColor: palette.accentColor.withValues(alpha: 0.16),
                        borderColor: palette.accentColor.withValues(alpha: 0.5),
                        child: Icon(Icons.travel_explore_rounded, size: 20, color: palette.accentColor),
                      ),
                    ],
                  ),
                ),

                // Live Filter Search Bar
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Container(
                    decoration: BoxDecoration(
                      color: palette.flatSurfaceColor(isDark),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: palette.crispBorderColor(isDark)),
                    ),
                    child: TextField(
                      controller: _searchController,
                      onChanged: (val) => setState(() => _filterQuery = val.trim()),
                      style: TextStyle(color: palette.primaryText, fontSize: 13),
                      decoration: InputDecoration(
                        hintText: 'Filter your listened songs by title or artist...',
                        hintStyle: TextStyle(color: palette.secondaryText, fontSize: 12.5),
                        prefixIcon: Icon(Icons.search_rounded, size: 18, color: palette.secondaryText),
                        suffixIcon: _filterQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(Icons.clear_rounded, size: 16, color: palette.secondaryText),
                                onPressed: () {
                                  _searchController.clear();
                                  setState(() => _filterQuery = '');
                                },
                              )
                            : null,
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),

                // Discover Online Banner
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: GlassButton(
                    onTap: () => YoutubeMusicSearchSheet.show(context),
                    tintColor: palette.accentColor.withValues(alpha: 0.14),
                    borderColor: palette.accentColor.withValues(alpha: 0.45),
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: palette.accentColor.withValues(alpha: 0.22),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.auto_awesome, size: 14, color: palette.accentColor),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Search & Stream Online Songs',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primaryText,
                                ),
                              ),
                              Text(
                                'Find any track on YouTube Music & add directly',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: palette.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded, size: 13, color: palette.secondaryText),
                      ],
                    ),
                  ),
                ),

                // Header for Listened History
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'LISTENED HISTORY & LIBRARY',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.8,
                          color: palette.secondaryText,
                        ),
                      ),
                      Text(
                        '${availableSongs.length} songs',
                        style: TextStyle(
                          fontSize: 11,
                          color: palette.secondaryText,
                        ),
                      ),
                    ],
                  ),
                ),

                // Scrollable Available Songs List
                Expanded(
                  child: availableSongs.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.music_note_rounded,
                                  size: 48,
                                  color: palette.secondaryText.withValues(alpha: 0.35),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  _filterQuery.isNotEmpty
                                      ? 'No matching songs found'
                                      : 'All library songs are already in this playlist ✦',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: palette.secondaryText,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(
                            parent: AlwaysScrollableScrollPhysics(),
                          ),
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                          itemCount: availableSongs.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final song = availableSongs[index];

                            return GlassCard(
                              enableBlur: false,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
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
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          song.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.primaryText,
                                            fontSize: 13.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          song.artist,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: palette.secondaryText,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton(
                                    icon: Icon(
                                      Icons.add_circle_rounded,
                                      color: palette.accentColor,
                                      size: 26,
                                    ),
                                    onPressed: () {
                                      HapticFeedback.lightImpact();
                                      audioProvider.addSongToPlaylist(widget.playlist.id, song.id);
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Added "${song.title}" to ${widget.playlist.title} ✦'),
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
                ),
              ],
            ),
          ),
        ),
    );
  }
}
