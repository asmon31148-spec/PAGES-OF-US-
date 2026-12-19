import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/services/music_download_service.dart';
import '../../../core/services/youtube_music_service.dart';
import '../widgets/music_interactive_scrubber.dart';
import '../widgets/lyrics_sheet.dart';
import '../widgets/youtube_music_search_sheet.dart';
import 'artist_detail_screen.dart';
import 'listen_together_screen.dart';

class NowPlayingScreen extends StatefulWidget {
  const NowPlayingScreen({super.key});

  @override
  State<NowPlayingScreen> createState() => _NowPlayingScreenState();
}

class _NowPlayingScreenState extends State<NowPlayingScreen> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _lyricsKey = GlobalKey();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToLyrics() {
    HapticFeedback.lightImpact();
    final ctx = _lyricsKey.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = context.watch<AudioProvider>();
    final downloader = context.watch<MusicDownloadService>();
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final primaryBtnBg = palette.resolvedPrimaryButtonBg;
    final primaryBtnFg = ThemePalette.contrastTextOn(primaryBtnBg);
    final currentSong = audioProvider.currentSong;
    final isPlaying = audioProvider.isSongPlaying;
    final isBuffering = audioProvider.isSongBuffering;
    final dur = audioProvider.songDuration;

    final isDownloaded = currentSong.isLocal || downloader.isDownloaded(currentSong.id);
    final downloadProg = downloader.getDownloadProgress(currentSong.id);
    final isDownloading = downloadProg != null && downloadProg < 1.0;
    final coverColor = currentSong.coverColor;

    return Scaffold(
      backgroundColor: palette.canvasBackground,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Stack(
            children: [
              // Soft top radial glow behind album artwork
              Positioned(
                top: -40,
                left: 0,
                right: 0,
                height: 380,
                child: IgnorePointer(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.topCenter,
                        radius: 0.9,
                        colors: [
                          coverColor.withValues(alpha: isDark ? 0.22 : 0.14),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Scrollable Player + Inline Lyrics
            SingleChildScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              child: Column(
                children: [
                  SizedBox(
                    height: MediaQuery.sizeOf(context).height -
                        MediaQuery.paddingOf(context).vertical -
                        12,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      child: Column(
                children: [
                  // 1. Top Bar: Dismiss Chevron, Header Source Label, Speed/Sleep/Queue
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.crispBorderColor(isDark)),
                          ),
                          child: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: palette.primaryText,
                            size: 24,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            final m = audioProvider.lastPlaybackMetrics;
                            if (m == null) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  'Engine: just_audio • Source: ${m.source} • Init: ${m.initMs}ms',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                duration: const Duration(seconds: 2),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'PLAYING FROM SANCTUARY',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.3,
                                  color: palette.accentColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                currentSong.isLocal
                                    ? 'Offline Storage'
                                    : (currentSong.addedBy.isNotEmpty &&
                                            !currentSong.addedBy.toLowerCase().contains('youtube')
                                        ? currentSong.addedBy
                                        : 'Sanctuary Audio'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: palette.secondaryText,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              audioProvider.cyclePlaybackSpeed();
                            },
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                color: (audioProvider.playbackSpeed - 1.0).abs() > 0.01
                                    ? palette.accentColor.withValues(alpha: 0.18)
                                    : palette.flatSurfaceColor(isDark),
                                border: Border.all(
                                  color: (audioProvider.playbackSpeed - 1.0).abs() > 0.01
                                      ? palette.accentColor
                                      : palette.crispBorderColor(isDark),
                                ),
                              ),
                              child: Center(
                                child: Text(
                                  '${audioProvider.playbackSpeed}x',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: (audioProvider.playbackSpeed - 1.0).abs() > 0.01
                                        ? palette.accentColor
                                        : palette.primaryText,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _showSleepTimerSheet(context, audioProvider, palette, isDark),
                            child: Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 9),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                color: (audioProvider.sleepTimerRemaining != null ||
                                        audioProvider.sleepAtEndOfTrack)
                                    ? palette.accentColor.withValues(alpha: 0.18)
                                    : palette.flatSurfaceColor(isDark),
                                border: Border.all(
                                  color: (audioProvider.sleepTimerRemaining != null ||
                                          audioProvider.sleepAtEndOfTrack)
                                      ? palette.accentColor
                                      : palette.crispBorderColor(isDark),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.bedtime_outlined,
                                    color: (audioProvider.sleepTimerRemaining != null ||
                                            audioProvider.sleepAtEndOfTrack)
                                        ? palette.accentColor
                                        : palette.primaryText,
                                    size: 17,
                                  ),
                                  if (audioProvider.sleepTimerRemaining != null) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '${audioProvider.sleepTimerRemaining!.inMinutes}m',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ] else if (audioProvider.sleepAtEndOfTrack) ...[
                                    const SizedBox(width: 4),
                                    Text(
                                      '1x',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => _showQueueBottomSheet(context, audioProvider),
                            child: Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: palette.flatSurfaceColor(isDark),
                                shape: BoxShape.circle,
                                border: Border.all(color: palette.crispBorderColor(isDark)),
                              ),
                              child: Icon(
                                Icons.queue_music_rounded,
                                color: palette.primaryText,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const Spacer(flex: 1),

                  // 2. Large High-Definition Album Artwork Hero (swipe left/right to skip)
                  Center(
                    child: GestureDetector(
                      onHorizontalDragEnd: (details) {
                        final v = details.primaryVelocity ?? 0;
                        if (v.abs() < 280) return;
                        HapticFeedback.lightImpact();
                        if (v < 0) {
                          audioProvider.nextSong();
                        } else {
                          audioProvider.prevSong();
                        }
                      },
                      child: Container(
                      width: 290,
                      height: 290,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(28),
                        boxShadow: [
                          BoxShadow(
                            color: coverColor.withOpacity(0.35),
                            blurRadius: 36,
                            spreadRadius: 2,
                            offset: const Offset(0, 14),
                          ),
                          BoxShadow(
                            color: Colors.black.withOpacity(0.6),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(28),
                        child: currentSong.thumbnailUrl != null && currentSong.thumbnailUrl!.isNotEmpty
                            ? Container(
                                color: isDark
                                    ? const Color(0xFF12141C)
                                    : coverColor.withValues(alpha: 0.14),
                                child: CachedNetworkImage(
                                  imageUrl: currentSong.thumbnailUrl!,
                                  memCacheWidth: 720,
                                  fadeInDuration: Duration.zero,
                                  fadeOutDuration: Duration.zero,
                                  fit: BoxFit.cover,
                                  placeholder: (_, __) => Container(
                                    color: coverColor,
                                    child: const Center(
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  errorWidget: (_, __, ___) => _buildFallbackVinyl(coverColor),
                                ),
                              )
                            : _buildFallbackVinyl(coverColor),
                      ),
                    ),
                    ),
                  ),

                  const Spacer(flex: 1),

                  // 3. Track Details Row & Quick Actions (Download + Lyrics)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isBuffering
                                  ? (audioProvider.bufferingSongTitle ?? currentSong.title)
                                  : currentSong.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 18.5,
                                height: 1.22,
                                fontWeight: FontWeight.bold,
                                color: palette.primaryText,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            GestureDetector(
                              onTap: () {
                                if (currentSong.artist.trim().isNotEmpty) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ArtistDetailScreen(
                                        artistName: currentSong.artist.trim(),
                                        initialCoverUrl: currentSong.thumbnailUrl,
                                      ),
                                    ),
                                  );
                                }
                              },
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      currentSong.artist,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: palette.secondaryText,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 3),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: palette.secondaryText,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Lyrics Pill Button — smoothly scrolls down to inline lyrics
                      GestureDetector(
                        onTap: _scrollToLyrics,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: palette.crispBorderColor(isDark)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.mic_external_on_rounded, size: 14, color: palette.accentColor),
                              const SizedBox(width: 4),
                              Text(
                                'Lyrics',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: palette.accentColor,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Download Offline Button
                      GestureDetector(
                        onTap: () async {
                          if (isDownloaded) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('"${currentSong.title}" is saved in offline storage ✦'),
                                behavior: SnackBarBehavior.floating,
                                duration: const Duration(seconds: 2),
                              ),
                            );
                            return;
                          }
                          if (isDownloading) return;

                          // Trigger explicit manual download
                          final track = YoutubeTrack(
                            id: currentSong.id,
                            title: currentSong.title,
                            artist: currentSong.artist,
                            durationSeconds: currentSong.durationSeconds,
                            thumbnailUrl: currentSong.thumbnailUrl ?? '',
                            audioStreamUrl: currentSong.audioUrl,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Downloading "${currentSong.title}"...'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                          final ok = await downloader.downloadTrack(track);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Downloaded "${currentSong.title}" for offline playback!'
                                      : 'Download failed. Please try again.',
                                ),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDownloaded ? palette.accentColor : palette.crispBorderColor(isDark),
                            ),
                          ),
                          child: Center(
                            child: isDownloading
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      value: downloadProg,
                                      strokeWidth: 2,
                                      color: palette.accentColor,
                                    ),
                                  )
                                : Icon(
                                    isDownloaded ? Icons.download_done_rounded : Icons.download_rounded,
                                    color: isDownloaded ? palette.accentColor : palette.secondaryText,
                                    size: 18,
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Star / Favorite Button
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          audioProvider.toggleFavorite(currentSong.id);
                        },
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: audioProvider.isFavorite(currentSong.id)
                                  ? palette.accentColor
                                  : palette.crispBorderColor(isDark),
                            ),
                          ),
                          child: Center(
                            child: Icon(
                              audioProvider.isFavorite(currentSong.id)
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color: audioProvider.isFavorite(currentSong.id)
                                  ? palette.accentColor
                                  : palette.secondaryText,
                              size: 19,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  // 4. Interactive Music Scrubber with Live Timestamp Display
                  ValueListenableBuilder<Duration>(
                    valueListenable: audioProvider.songPositionNotifier,
                    builder: (context, livePos, _) {
                      return MusicInteractiveScrubber(
                        position: livePos,
                        duration: dur,
                        activeColor: palette.accentColor,
                        inactiveColor: palette.subtleFillColor(isDark),
                        onSeek: (target) => audioProvider.seekSong(target),
                      );
                    },
                  ),

                  const SizedBox(height: 18),

                  // 5. Main Transport Controls: Shuffle, Prev, Play/Pause, Next, Repeat
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      // Shuffle Button
                      IconButton(
                        icon: Icon(
                          Icons.shuffle_rounded,
                          color: audioProvider.isShuffle
                              ? palette.accentColor
                              : palette.secondaryText.withValues(alpha: 0.55),
                          size: 24,
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          audioProvider.toggleShuffle();
                        },
                      ),

                      // Previous / -15s for podcasts
                      IconButton(
                        icon: Icon(
                          currentSong.durationSeconds >= 600
                              ? Icons.replay_10_rounded
                              : Icons.skip_previous_rounded,
                          color: palette.primaryText,
                          size: 34,
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          if (currentSong.durationSeconds >= 600) {
                            final next = audioProvider.songPosition - const Duration(seconds: 15);
                            audioProvider.seekSong(next < Duration.zero ? Duration.zero : next);
                          } else {
                            audioProvider.prevSong();
                          }
                        },
                      ),

                      // Large Circular Primary Play/Pause Button
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          audioProvider.toggleSongPlay();
                        },
                        child: Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: primaryBtnBg,
                            boxShadow: [
                              BoxShadow(
                                color: primaryBtnBg.withValues(alpha: 0.36),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Center(
                            child: isBuffering
                                ? SizedBox(
                                    width: 28,
                                    height: 28,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.8,
                                      color: primaryBtnFg,
                                    ),
                                  )
                                : Icon(
                                    isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    color: primaryBtnFg,
                                    size: 38,
                                  ),
                          ),
                        ),
                      ),

                      // Next / +30s for podcasts
                      IconButton(
                        icon: Icon(
                          currentSong.durationSeconds >= 600
                              ? Icons.forward_30_rounded
                              : Icons.skip_next_rounded,
                          color: palette.primaryText,
                          size: 34,
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          if (currentSong.durationSeconds >= 600) {
                            final maxDur = audioProvider.songDuration;
                            final next = audioProvider.songPosition + const Duration(seconds: 30);
                            audioProvider.seekSong(
                              maxDur.inSeconds > 0 && next > maxDur ? maxDur : next,
                            );
                          } else {
                            audioProvider.nextSong();
                          }
                        },
                      ),

                      // Repeat Mode Button
                      IconButton(
                        icon: Icon(
                          audioProvider.isRepeatOne ? Icons.repeat_one_rounded : Icons.repeat_rounded,
                          color: audioProvider.isRepeatOne
                              ? palette.accentColor
                              : palette.secondaryText.withValues(alpha: 0.55),
                          size: 24,
                        ),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          audioProvider.toggleRepeat();
                        },
                      ),
                    ],
                  ),

                  const Spacer(flex: 1),

                  // 6. Bottom Row: Listen Together with Partner Quick Launcher
                  GestureDetector(
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ListenTogetherScreen()),
                      );
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: palette.flatSurfaceColor(isDark),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: palette.crispBorderColor(isDark)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: primaryBtnBg,
                            ),
                            child: Center(
                              child: Icon(Icons.people_outline_rounded, color: primaryBtnFg, size: 16),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Listen together with your partner ✦',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.primaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 8),
                ],
              ),
            ),
                  ),
                  // Inline Scrollable Synced Lyrics (with Romanized English + Original)
                  Padding(
                    key: _lyricsKey,
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                    child: InlineLyricsSection(
                      title: currentSong.title,
                      artist: currentSong.artist,
                      durationSeconds: currentSong.durationSeconds,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }

  Widget _buildFallbackVinyl(Color coverColor) {
    return Container(
      color: coverColor,
      child: Center(
        child: Container(
          width: 100,
          height: 100,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.black.withOpacity(0.4),
            border: Border.all(color: Colors.white24, width: 2),
          ),
          child: const Center(
            child: Icon(Icons.music_note_rounded, color: Colors.white, size: 48),
          ),
        ),
      ),
    );
  }

  void _showSleepTimerSheet(
    BuildContext context,
    AudioProvider provider,
    ThemePalette palette,
    bool isDark,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(ctx).viewPadding.bottom + 20,
        ),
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
              'Sleep Timer',
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: palette.primaryText,
              ),
            ),
            const SizedBox(height: 12),
            for (final opt in const [
              ('15 minutes', Duration(minutes: 15)),
              ('30 minutes', Duration(minutes: 30)),
              ('45 minutes', Duration(minutes: 45)),
              ('1 hour', Duration(hours: 1)),
            ])
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.timer_outlined, color: palette.accentColor),
                title: Text(opt.$1, style: TextStyle(color: palette.primaryText)),
                onTap: () {
                  provider.startSleepTimer(opt.$2);
                  Navigator.pop(ctx);
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.music_off_rounded, color: palette.accentColor),
              title: Text('End of current track', style: TextStyle(color: palette.primaryText)),
              onTap: () {
                provider.setSleepAtEndOfTrack();
                Navigator.pop(ctx);
              },
            ),
            if (provider.sleepTimerRemaining != null || provider.sleepAtEndOfTrack)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.close_rounded, color: Colors.redAccent),
                title: const Text('Turn off timer', style: TextStyle(color: Colors.redAccent)),
                onTap: () {
                  provider.cancelSleepTimer();
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  void _showQueueBottomSheet(BuildContext context, AudioProvider provider) {
    final themeProvider = context.read<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final songs = provider.songs;
            final curIdx = provider.currentSongIndex;
            final upcoming = curIdx + 1 < songs.length
                ? songs.sublist(curIdx + 1)
                : const [];
            return Container(
              height: MediaQuery.of(ctx).size.height * 0.65,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: palette.flatSurfaceColor(isDark),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(color: palette.crispBorderColor(isDark)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Up Next (${upcoming.length})',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: palette.primaryText,
                        ),
                      ),
                      Row(
                        children: [
                          if (upcoming.isNotEmpty)
                            TextButton(
                              onPressed: () {
                                provider.clearUpcomingQueue();
                                setSheetState(() {});
                              },
                              child: Text('Clear', style: TextStyle(color: palette.secondaryText)),
                            ),
                          GestureDetector(
                            onTap: () => Navigator.pop(ctx),
                            child: Icon(Icons.close_rounded, color: palette.secondaryText, size: 22),
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (songs.isNotEmpty && curIdx < songs.length) ...[
                    const SizedBox(height: 6),
                    Text(
                      'NOW PLAYING: ${songs[curIdx].title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.accentColor,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Expanded(
                    child: upcoming.isEmpty
                        ? Center(
                            child: Text(
                              'Queue is empty — tap ⋮ on any song to queue it next.',
                              style: TextStyle(color: palette.secondaryText, fontSize: 12.5),
                            ),
                          )
                        : ReorderableListView.builder(
                            itemCount: upcoming.length,
                            onReorder: (oldIdx, newIdx) {
                              provider.reorderUpcomingQueue(oldIdx, newIdx);
                              setSheetState(() {});
                            },
                            itemBuilder: (context, idx) {
                              final song = upcoming[idx];
                              return ListTile(
                                key: ValueKey('q_${song.id}_$idx'),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                leading: ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: song.thumbnailUrl != null && song.thumbnailUrl!.isNotEmpty
                                      ? CachedNetworkImage(
                                          imageUrl: song.thumbnailUrl!,
                                          width: 44,
                                          height: 44,
                                          fit: BoxFit.cover,
                                          errorWidget: (_, __, ___) =>
                                              Container(width: 44, height: 44, color: song.coverColor),
                                        )
                                      : Container(width: 44, height: 44, color: song.coverColor),
                                ),
                                title: Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: palette.primaryText,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 14,
                                  ),
                                ),
                                subtitle: Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(color: palette.secondaryText, fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.close_rounded, size: 18, color: palette.secondaryText),
                                      onPressed: () {
                                        provider.removeSongFromUpcoming(idx);
                                        setSheetState(() {});
                                      },
                                    ),
                                    Icon(Icons.drag_handle_rounded, color: palette.secondaryText),
                                  ],
                                ),
                                onTap: () {
                                  provider.selectSong(curIdx + 1 + idx);
                                  Navigator.pop(ctx);
                                },
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
