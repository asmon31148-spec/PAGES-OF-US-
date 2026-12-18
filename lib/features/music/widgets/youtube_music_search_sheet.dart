import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/services/youtube_music_service.dart';
import '../../../core/services/music_download_service.dart';
import '../screens/now_playing_screen.dart';

/// Full-Screen Music Discovery Screen with Curated Recommendations & 3-Dot Menu
class YoutubeMusicSearchSheet extends StatefulWidget {
  final String? initialQuery;
  const YoutubeMusicSearchSheet({super.key, this.initialQuery});

  static Future<void> show(BuildContext context, {String? initialQuery}) {
    HapticFeedback.lightImpact();
    return Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => YoutubeMusicSearchSheet(initialQuery: initialQuery),
        fullscreenDialog: true,
      ),
    );
  }

  @override
  State<YoutubeMusicSearchSheet> createState() => _YoutubeMusicSearchSheetState();
}

class _YoutubeMusicSearchSheetState extends State<YoutubeMusicSearchSheet> {
  final TextEditingController _searchController = TextEditingController();
  Timer? _debounceTimer;

  bool _isLoading = false;
  List<YoutubeTrack> _searchResults = [];
  String? _errorMessage;
  List<String> _recentSearches = [];
  static const _recentKey = 'yt_recent_searches_v1';

  final List<String> _quickVibes = [
    '✨ Top Hits',
    'Podcasts',
    'Midnight Lo-Fi',
    'Acoustic Covers',
    'Arijit Singh',
    'Ed Sheeran',
    'Taylor Swift',
    'Atif Aslam',
    'Coke Studio',
    'Romantic Bollywood',
    'Ghazals & Poetry',
    'Shreya Ghoshal',
  ];

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
    if (widget.initialQuery != null && widget.initialQuery!.isNotEmpty) {
      _searchController.text = widget.initialQuery!;
      _performSearch(widget.initialQuery!);
    } else {
      // Load diverse top hits by default
      _performSearch('Top Romantic Songs');
    }
  }

  Future<void> _loadRecentSearches() async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_recentKey) ?? [];
    if (mounted) setState(() => _recentSearches = list);
  }

  Future<void> _saveRecentSearch(String q) async {
    final clean = q.trim();
    if (clean.isEmpty || clean == 'Top Romantic Songs') return;
    final next = [clean, ..._recentSearches.where((e) => e.toLowerCase() != clean.toLowerCase())]
        .take(8)
        .toList();
    if (mounted) setState(() => _recentSearches = next);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_recentKey, next);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 500), () {
      if (query.trim().isNotEmpty) {
        _performSearch(query.trim());
      }
    });
  }

  Future<void> _performSearch(String query) async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      _saveRecentSearch(query);
      final results = await YoutubeMusicService.instance.search(query);
      if (results.isNotEmpty) {
        YoutubeMusicService.instance.prefetchStreamUrls(
          results.take(3).map((t) => t.id),
        );
      }
      if (mounted) {
        setState(() {
          _searchResults = results;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Could not load tracks. Check your connection.';
          _isLoading = false;
        });
      }
    }
  }

  void _playTrack(BuildContext context, AudioProvider audio, YoutubeTrack track) async {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    await audio.playYoutubeTrack(track);
    if (audio.lastPlayError != null && context.mounted) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(audio.lastPlayError!, style: const TextStyle(color: Colors.white)),
          backgroundColor: const Color(0xFF2E1A1A),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
      audio.clearPlayError();
    }
  }

  void _showTrackOptions(BuildContext context, YoutubeTrack track) {
    HapticFeedback.lightImpact();
    final audio = context.read<AudioProvider>();
    final downloader = context.read<MusicDownloadService>();
    final isDownloaded = downloader.isDownloaded(track.id);
    final downloadProg = downloader.getDownloadProgress(track.id);
    final isDownloading = downloadProg != null && downloadProg < 1.0;

    final themeProvider = context.read<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: palette.flatSurfaceColor(isDark),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border.all(color: palette.crispBorderColor(isDark)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Track header
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: track.thumbnailUrl.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: track.thumbnailUrl,
                            width: 48,
                            height: 48,
                            memCacheWidth: 150,
                            fadeInDuration: Duration.zero,
                            fadeOutDuration: Duration.zero,
                            fit: BoxFit.cover,
                            errorWidget: (_, __, ___) => Container(
                              width: 48,
                              height: 48,
                              color: palette.subtleFillColor(isDark),
                              child: Icon(Icons.music_note, color: palette.secondaryText),
                            ),
                          )
                        : Container(
                            width: 48,
                            height: 48,
                            color: palette.subtleFillColor(isDark),
                            child: Icon(Icons.music_note, color: palette.secondaryText),
                          ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.primaryText,
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${track.artist}  •  ${track.durationFormatted}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: palette.secondaryText,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Divider(color: palette.crispBorderColor(isDark), height: 1),
              const SizedBox(height: 8),

              // Option 1: Add to Playlist
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(Icons.playlist_add_rounded, color: palette.accentColor, size: 24),
                title: Text('Add to Playlist', style: TextStyle(color: palette.primaryText, fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text('Save to your custom playlists', style: TextStyle(color: palette.secondaryText, fontSize: 11)),
                onTap: () {
                  Navigator.pop(ctx);
                  _showAddToPlaylistSheet(context, track);
                },
              ),

              // Option 2: Queue Next
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(Icons.queue_music_rounded, color: palette.resolvedSecondaryButtonBg(isDark), size: 24),
                title: Text('Play Next in Queue', style: TextStyle(color: palette.primaryText, fontSize: 14, fontWeight: FontWeight.w600)),
                subtitle: Text('Add to your and partner\'s upcoming queue', style: TextStyle(color: palette.secondaryText, fontSize: 11)),
                onTap: () {
                  HapticFeedback.mediumImpact();
                  audio.queueYoutubeTrack(track);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Queued "${track.title}" next ✦'),
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                },
              ),

              // Option 3: Download Offline
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: Icon(
                  isDownloaded ? Icons.check_circle_rounded : Icons.download_rounded,
                  color: isDownloaded ? palette.accentColor : palette.secondaryText,
                  size: 24,
                ),
                title: Text(
                  isDownloaded ? 'Downloaded to Sanctuary' : (isDownloading ? 'Downloading...' : 'Download Offline'),
                  style: TextStyle(
                    color: isDownloaded ? palette.accentColor : palette.primaryText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  isDownloaded ? 'Available anytime without internet' : 'Save for offline streaming',
                  style: TextStyle(color: palette.secondaryText, fontSize: 11),
                ),
                onTap: isDownloaded || isDownloading
                    ? null
                    : () async {
                        Navigator.pop(ctx);
                        HapticFeedback.lightImpact();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Downloading "${track.title}"...'),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                        final ok = await downloader.downloadTrack(track);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok ? 'Saved "${track.title}" offline! 🎵' : 'Could not download "${track.title}".',
                              ),
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              duration: const Duration(seconds: 2),
                            ),
                          );
                        }
                      },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCreatePlaylistForTrackDialog(BuildContext context, YoutubeTrack track) {
    final titleCtrl = TextEditingController();
    final themeProvider = context.read<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final primaryBtnBg = palette.resolvedPrimaryButtonBg;
    final primaryBtnFg = ThemePalette.contrastTextOn(primaryBtnBg);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: palette.flatSurfaceColor(isDark),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border.all(color: palette.crispBorderColor(isDark)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Create New Playlist',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: palette.primaryText),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: titleCtrl,
                style: TextStyle(fontSize: 13, color: palette.primaryText),
                decoration: InputDecoration(
                  hintText: 'Playlist Name (e.g. Calm Nights, Acoustic)',
                  hintStyle: TextStyle(color: palette.secondaryText),
                  filled: true,
                  fillColor: palette.subtleFillColor(isDark),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isNotEmpty) {
                      final audio = context.read<AudioProvider>();
                      final pl = audio.createPlaylist(title, []);
                      audio.addYoutubeTrackToPlaylist(pl.id, track);
                      Navigator.pop(ctx);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Created "$title" and added "${track.title}" ✦'),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBtnBg,
                    foregroundColor: primaryBtnFg,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: const Text('Create Playlist & Add ✦', style: TextStyle(fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAddToPlaylistSheet(BuildContext context, YoutubeTrack track) {
    HapticFeedback.lightImpact();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Consumer<AudioProvider>(
        builder: (context, audio, _) {
          final playlists = audio.playlists;
          final themeProvider = context.watch<ThemeProvider>();
          final palette = themeProvider.currentPalette;
          final isDark = themeProvider.isDark;

          return Container(
            height: MediaQuery.of(context).size.height * 0.72,
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(
              color: palette.flatSurfaceColor(isDark),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              border: Border.all(color: palette.crispBorderColor(isDark)),
            ),
            child: SafeArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Add to Playlist',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: palette.primaryText,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, color: palette.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(ctx),
                        child: Icon(Icons.close_rounded, color: palette.secondaryText, size: 22),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  // + Create New Playlist Action Button
                  GestureDetector(
                    onTap: () {
                      Navigator.pop(ctx);
                      _showCreatePlaylistForTrackDialog(context, track);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: palette.accentColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: palette.accentColor.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.add_circle_outline_rounded, color: palette.accentColor, size: 22),
                          const SizedBox(width: 12),
                          Text(
                            'Create New Playlist',
                            style: TextStyle(
                              color: palette.accentColor,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (playlists.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 24),
                      child: Center(
                        child: Text(
                          'No playlists yet. Go to Playlists tab to create one!',
                          style: TextStyle(color: palette.secondaryText, fontSize: 13),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.separated(
                        itemCount: playlists.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, i) {
                          final pl = playlists[i];
                          final contains = pl.songIds.contains(track.id);
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            tileColor: palette.subtleFillColor(isDark),
                            leading: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: pl.coverColor.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Center(
                                child: Icon(Icons.music_note_rounded, color: pl.coverColor, size: 20),
                              ),
                            ),
                            title: Text(
                              pl.title,
                              style: TextStyle(color: palette.primaryText, fontSize: 13.5, fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              '${pl.songIds.length} songs',
                              style: TextStyle(color: palette.secondaryText, fontSize: 11),
                            ),
                            trailing: contains
                                ? Icon(Icons.check_circle_rounded, color: palette.resolvedSecondaryButtonBg(isDark), size: 22)
                                : Icon(Icons.add_circle_outline_rounded, color: palette.accentColor, size: 22),
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              audio.addYoutubeTrackToPlaylist(pl.id, track);
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Added "${track.title}" to ${pl.title} ✦'),
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioProvider>();
    final currentSong = audio.currentSong;
    final isPlaying = audio.isSongPlaying;
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final primaryBtnBg = palette.resolvedPrimaryButtonBg;
    final primaryBtnFg = ThemePalette.contrastTextOn(primaryBtnBg);

    return Scaffold(
      backgroundColor: palette.canvasBackground,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Top App Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: palette.flatSurfaceColor(isDark),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.crispBorderColor(isDark)),
                      ),
                      child: IconButton(
                        icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 18),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: palette.accentColor.withValues(alpha: 0.45)),
                      ),
                      alignment: Alignment.center,
                      child: const Text('🎵', style: TextStyle(fontSize: 18)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Music Discovery',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: palette.primaryText,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Text(
                            'Stream & queue any track in your sanctuary ✦',
                            style: TextStyle(fontSize: 11, color: palette.secondaryText),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: palette.flatSurfaceColor(isDark),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: palette.crispBorderColor(isDark)),
                      ),
                      child: IconButton(
                        icon: Icon(Icons.close_rounded, color: palette.secondaryText, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ),
                  ],
                ),
              ),

              // Search Input Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.flatSurfaceColor(isDark),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: palette.crispBorderColor(isDark), width: 1),
                  ),
                  child: TextField(
                    controller: _searchController,
                    autofocus: false,
                    style: TextStyle(color: palette.primaryText, fontSize: 14),
                    onChanged: _onSearchChanged,
                    onSubmitted: _performSearch,
                    decoration: InputDecoration(
                      hintText: 'Search songs, podcasts, YouTube or paste link...',
                      hintStyle: TextStyle(color: palette.secondaryText, fontSize: 13.5),
                      prefixIcon: Icon(Icons.search_rounded, color: palette.accentColor, size: 22),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              icon: Icon(Icons.clear_rounded, color: palette.secondaryText, size: 18),
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                            )
                          : null,
                      filled: false,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Recent Searches Chips
              if (_recentSearches.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: SizedBox(
                    height: 30,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _recentSearches.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 6),
                      itemBuilder: (context, idx) {
                        final q = _recentSearches[idx];
                        return GestureDetector(
                          onTap: () {
                            HapticFeedback.selectionClick();
                            _searchController.text = q;
                            _performSearch(q);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: palette.subtleFillColor(isDark),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: palette.crispBorderColor(isDark)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.history_rounded, size: 12, color: palette.secondaryText),
                                const SizedBox(width: 4),
                                Text(
                                  q,
                                  style: TextStyle(fontSize: 11, color: palette.primaryText),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

              // Quick Vibe Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  scrollDirection: Axis.horizontal,
                  itemCount: _quickVibes.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final vibe = _quickVibes[idx];
                    final isTopHits = vibe.startsWith('✨');
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        final query = isTopHits ? 'Top Romantic Songs' : vibe;
                        _searchController.text = query;
                        _performSearch(query);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 7),
                        decoration: BoxDecoration(
                          color: isTopHits
                              ? palette.accentColor.withValues(alpha: isDark ? 0.22 : 0.14)
                              : palette.flatSurfaceColor(isDark),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: isTopHits
                                ? palette.accentColor.withValues(alpha: 0.6)
                                : palette.crispBorderColor(isDark),
                            width: 1,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          vibe,
                          style: TextStyle(
                            fontSize: 12,
                            color: isTopHits ? palette.accentColor : palette.primaryText,
                            fontWeight: isTopHits ? FontWeight.w700 : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 14),

              // Search Results / Loading / Empty
              Expanded(
                child: _isLoading
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(strokeWidth: 2.5, color: palette.accentColor),
                            const SizedBox(height: 12),
                            Text(
                              'Searching music catalog...',
                              style: TextStyle(fontSize: 12, color: palette.secondaryText),
                            ),
                          ],
                        ),
                      )
                    : _errorMessage != null
                        ? Center(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(color: palette.secondaryText, fontSize: 13),
                            ),
                          )
                        : _searchResults.isEmpty
                            ? Center(
                                child: Text(
                                  'No tracks found. Try another search.',
                                  style: TextStyle(color: palette.secondaryText, fontSize: 13),
                                ),
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                                itemCount: _searchResults.length,
                                itemBuilder: (context, idx) {
                                  final track = _searchResults[idx];
                                  final isThisPlaying = (currentSong.id == track.id || currentSong.youtubeId == track.id) && isPlaying;
                                  final isThisBuffering = audio.isSongBuffering && audio.bufferingSongTitle == track.title;

                                  return Container(
                                    margin: const EdgeInsets.only(bottom: 8),
                                    decoration: BoxDecoration(
                                      color: isThisPlaying
                                          ? palette.accentColor.withValues(alpha: isDark ? 0.16 : 0.10)
                                          : palette.flatSurfaceColor(isDark),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isThisPlaying
                                            ? palette.accentColor.withValues(alpha: 0.55)
                                            : palette.crispBorderColor(isDark),
                                        width: 1,
                                      ),
                                    ),
                                    child: ListTile(
                                      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                          leading: ClipRRect(
                                            borderRadius: BorderRadius.circular(12),
                                            child: track.thumbnailUrl.isNotEmpty
                                                ? CachedNetworkImage(
                                                    imageUrl: track.thumbnailUrl,
                                                    width: 48,
                                                    height: 48,
                                                    memCacheWidth: 150,
                                                    fadeInDuration: Duration.zero,
                                                    fadeOutDuration: Duration.zero,
                                                    fit: BoxFit.cover,
                                                    placeholder: (_, __) => Container(
                                                      color: palette.subtleFillColor(isDark),
                                                      child: Icon(Icons.music_note, color: palette.secondaryText),
                                                    ),
                                                    errorWidget: (_, __, ___) => Container(
                                                      color: palette.subtleFillColor(isDark),
                                                      child: Icon(Icons.music_note, color: palette.secondaryText),
                                                    ),
                                                  )
                                                : Container(
                                                    width: 48,
                                                    height: 48,
                                                    color: palette.subtleFillColor(isDark),
                                                    child: Icon(Icons.music_note, color: palette.secondaryText),
                                                  ),
                                          ),
                                          title: Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: isThisPlaying ? palette.accentColor : palette.primaryText,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          subtitle: Text(
                                            '${track.artist}  •  ${track.durationFormatted}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: palette.secondaryText,
                                              fontSize: 12,
                                            ),
                                          ),
                                          trailing: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (isThisBuffering)
                                                Padding(
                                                  padding: const EdgeInsets.all(8.0),
                                                  child: SizedBox(
                                                    width: 22,
                                                    height: 22,
                                                    child: CircularProgressIndicator(
                                                      strokeWidth: 2,
                                                      color: palette.accentColor,
                                                    ),
                                                  ),
                                                )
                                              else
                                                Container(
                                                  width: 36,
                                                  height: 36,
                                                  decoration: BoxDecoration(
                                                    shape: BoxShape.circle,
                                                    color: primaryBtnBg,
                                                  ),
                                                  child: IconButton(
                                                    padding: EdgeInsets.zero,
                                                    icon: Icon(
                                                      isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                                      color: primaryBtnFg,
                                                      size: 22,
                                                    ),
                                                    onPressed: () {
                                                      if (isThisPlaying) {
                                                        audio.pauseSong();
                                                      } else {
                                                        _playTrack(context, audio, track);
                                                      }
                                                    },
                                                  ),
                                                ),

                                              const SizedBox(width: 4),

                                              // 3-Dot More Menu
                                              IconButton(
                                                icon: Icon(
                                                  Icons.more_vert_rounded,
                                                  color: palette.secondaryText,
                                                  size: 20,
                                                ),
                                                tooltip: 'More Options',
                                                onPressed: () => _showTrackOptions(context, track),
                                              ),
                                            ],
                                          ),
                                          onTap: () => _playTrack(context, audio, track),
                                        ),
                                      );
                                },
                              ),
              ),

              // Persistent Floating Mini-Bar at bottom
              if (currentSong.title.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const NowPlayingScreen(),
                        ),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(color: palette.crispBorderColor(isDark), width: 1),
                          ),
                          child: Row(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: currentSong.thumbnailUrl != null && currentSong.thumbnailUrl!.isNotEmpty
                                    ? CachedNetworkImage(
                                        imageUrl: currentSong.thumbnailUrl!,
                                        width: 40,
                                        height: 40,
                                        memCacheWidth: 120,
                                        fadeInDuration: Duration.zero,
                                        fadeOutDuration: Duration.zero,
                                        fit: BoxFit.cover,
                                        errorWidget: (_, __, ___) => Container(
                                          width: 40,
                                          height: 40,
                                          color: currentSong.coverColor,
                                          child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                                        ),
                                      )
                                    : Container(
                                        width: 40,
                                        height: 40,
                                        color: currentSong.coverColor,
                                        child: const Icon(Icons.music_note, color: Colors.black87, size: 20),
                                      ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      currentSong.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.primaryText,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      currentSong.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: palette.secondaryText,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: primaryBtnBg,
                                ),
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: primaryBtnFg,
                                    size: 22,
                                  ),
                                  onPressed: () {
                                    HapticFeedback.lightImpact();
                                    audio.toggleSongPlay();
                                  },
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
      ),
    );
  }
}
