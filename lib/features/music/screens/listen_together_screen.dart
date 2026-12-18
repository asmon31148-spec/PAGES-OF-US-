import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../models/music_models.dart';
import '../widgets/music_interactive_scrubber.dart';
import '../widgets/youtube_music_search_sheet.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../widgets/glass/glass_card.dart';
import '../widgets/glass/glass_button.dart';
import '../widgets/glass/glass_sheet.dart';

class ListenTogetherScreen extends StatefulWidget {
  const ListenTogetherScreen({super.key});

  @override
  State<ListenTogetherScreen> createState() => _ListenTogetherScreenState();
}

class _ListenTogetherScreenState extends State<ListenTogetherScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final space = auth.space;
      if (space != null) {
        context.read<AudioProvider>().startListenTogether(
              space.id,
              userId: auth.user?.id,
              nickname: auth.user?.nickname,
            );
      }
    });
  }

  void _showQueuePlaylistSheet(BuildContext context, AudioProvider audioProvider) {
    HapticFeedback.lightImpact();
    final playlists = audioProvider.playlists;
    final themeProvider = context.read<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    GlassSheet.show(
      context,
      title: 'Queue a Playlist',
      child: playlists.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 24),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.playlist_play_rounded, size: 48, color: palette.secondaryText.withValues(alpha: 0.4)),
                    const SizedBox(height: 12),
                    Text(
                      'No playlists created yet',
                      style: TextStyle(color: palette.primaryText, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Create playlists in Music Sanctuary to queue them here for both of you.',
                      style: TextStyle(color: palette.secondaryText, fontSize: 13),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: playlists.length,
              separatorBuilder: (_, __) => Divider(color: palette.crispBorderColor(isDark), height: 1),
              itemBuilder: (context, index) {
                final pl = playlists[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: pl.coverColor.withValues(alpha: 0.20),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: pl.coverColor.withValues(alpha: 0.55), width: 1.2),
                        ),
                        child: Center(
                          child: Icon(Icons.music_note_rounded, color: pl.coverColor, size: 22),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              pl.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: palette.primaryText,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${pl.songCount} ${pl.songCount == 1 ? "track" : "tracks"}',
                              style: TextStyle(color: palette.secondaryText, fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: palette.accentColor,
                          foregroundColor: palette.onAccentText,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        onPressed: () {
                          audioProvider.queuePlaylist(pl);
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Queued "${pl.title}" (${pl.songCount} songs) to shared queue ✦'),
                              duration: const Duration(seconds: 2),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        icon: const Icon(Icons.queue_music_rounded, size: 16),
                        label: const Text(
                          'Queue All',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final audioProvider = context.read<AudioProvider>();
    final authProvider = context.watch<AuthProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;
    final primaryBtnBg = palette.resolvedPrimaryButtonBg;
    final primaryBtnFg = ThemePalette.contrastTextOn(primaryBtnBg);
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    final myName = (user?.nickname.isNotEmpty ?? false) ? user!.nickname : 'You';
    final partnerName = (partner?.nickname.isNotEmpty ?? false) ? partner!.nickname : 'Partner';
    final myInitial = myName.isNotEmpty ? myName[0].toUpperCase() : '♥';
    final partnerInitial = partnerName.isNotEmpty ? partnerName[0].toUpperCase() : '♥';

    final pairCode = (space?.pairCode != null && space!.pairCode.isNotEmpty) ? space.pairCode : 'SANCTUARY';

    final currentSong = context.select<AudioProvider, SongItem>((a) => a.currentSong);
    final isPlaying = context.select<AudioProvider, bool>((a) => a.isSongPlaying);
    final isBuffering = context.select<AudioProvider, bool>((a) => a.isSongBuffering);
    final bufferingTitle = context.select<AudioProvider, String?>((a) => a.bufferingSongTitle);
    final listenController = context.select<AudioProvider, String>((a) => a.listenController);
    final dur = context.select<AudioProvider, Duration>((a) => a.songDuration);

    // Upcoming queue
    final upcomingList = context.select<AudioProvider, List<SongItem>>((a) => a.upcomingSongs);
    final bottomPadding = MediaQuery.of(context).padding.bottom;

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
        body: SharedLivingThemeBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // 1. Top Glass Navigation Header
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Listen Together',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.bold,
                                color: palette.primaryText,
                                letterSpacing: -0.4,
                              ),
                            ),
                            Text(
                              'Synchronized audio room',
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
                      const SizedBox(width: 8),
                      GlassButton(
                        onTap: () => YoutubeMusicSearchSheet.show(context),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.search_rounded, size: 15, color: palette.accentColor),
                            const SizedBox(width: 4),
                            Text(
                              'Find Song',
                              style: TextStyle(
                                fontSize: 12,
                                color: palette.primaryText,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 2. Main Scrollable View
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.only(
                      left: 16,
                      right: 16,
                      top: 8,
                      bottom: bottomPadding + 36,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Connection Status Glass Card
                        GlassCard(
                          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  _buildAvatarCircle(user?.avatarUrl, myInitial, const Color(0xFF86EFAC)),
                                  const SizedBox(width: 14),
                                  GestureDetector(
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      final space = context.read<AuthProvider>().space;
                                      if (space != null) {
                                        audioProvider.startListenTogether(
                                          space.id,
                                          userId: user?.id,
                                          nickname: user?.nickname,
                                        );
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Syncing room with $partnerName ✦'),
                                            duration: const Duration(seconds: 2),
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    },
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: palette.subtleFillColor(isDark),
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isPlaying ? palette.accentColor : palette.resolvedSecondaryButtonBg(isDark),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            partner == null
                                                ? 'SOLO MODE'
                                                : (isPlaying ? 'STREAMING' : 'SYNCED'),
                                            style: TextStyle(
                                              color: palette.primaryText,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 1.2,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Icon(Icons.sync_rounded, size: 11, color: palette.secondaryText),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  _buildAvatarCircle(partner?.avatarUrl, partnerInitial, const Color(0xFFF97316)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Listening with $partnerName',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primaryText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                isPlaying ? 'In sync · Realtime audio stream ✦' : 'In sync · Ready to play',
                                style: TextStyle(fontSize: 12, color: palette.secondaryText),
                              ),
                              if (space != null) ...[
                                const SizedBox(height: 12),
                                GestureDetector(
                                  onTap: () async {
                                    HapticFeedback.lightImpact();
                                    await audioProvider.sendListenInvite(
                                      space.id,
                                      userId: user?.id,
                                      nickname: user?.nickname,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text('Sent Listen Together invite to $partnerName 🎧'),
                                          duration: const Duration(seconds: 2),
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    }
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: palette.accentColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: palette.accentColor.withValues(alpha: 0.45),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.notifications_active_rounded,
                                          size: 15,
                                          color: palette.accentColor,
                                        ),
                                        const SizedBox(width: 7),
                                        Text(
                                          'Invite $partnerName to Listen',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: palette.primaryText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Synchronized Now Playing Glass Card
                        GlassCard(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(16),
                                    child: currentSong.thumbnailUrl != null && currentSong.thumbnailUrl!.isNotEmpty
                                        ? CachedNetworkImage(
                                            imageUrl: currentSong.thumbnailUrl!,
                                            width: 58,
                                            height: 58,
                                            memCacheWidth: 180,
                                            fadeInDuration: Duration.zero,
                                            fadeOutDuration: Duration.zero,
                                            fit: BoxFit.cover,
                                            errorWidget: (_, __, ___) => Container(
                                              width: 58,
                                              height: 58,
                                              color: currentSong.coverColor,
                                              child: const Center(
                                                child: Icon(Icons.music_note_rounded, color: Colors.black87, size: 26),
                                              ),
                                            ),
                                          )
                                        : Container(
                                            width: 58,
                                            height: 58,
                                            decoration: BoxDecoration(
                                              borderRadius: BorderRadius.circular(16),
                                              color: currentSong.coverColor,
                                            ),
                                            child: const Center(
                                              child: Icon(Icons.music_note_rounded, color: Colors.black87, size: 26),
                                            ),
                                          ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          isBuffering
                                              ? (bufferingTitle ?? currentSong.title)
                                              : currentSong.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: palette.primaryText,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          isBuffering
                                              ? 'Buffering audio stream...'
                                              : (isPlaying
                                                  ? '${currentSong.artist} • Playing together ✦'
                                                  : '${currentSong.artist} • Paused on both phones'),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isPlaying ? palette.accentColor : palette.secondaryText,
                                            fontWeight: isPlaying ? FontWeight.w600 : FontWeight.normal,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              // Interactive Scrubber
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
                              const SizedBox(height: 12),

                              // Transport controls (-10s, Prev, Play/Pause, Next, +10s)
                              if (audioProvider.isPartnerLeading)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    '$partnerName is leading playback right now',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: palette.accentColor,
                                    ),
                                  ),
                                ),
                              Opacity(
                                opacity: audioProvider.canControlSharedPlayback ? 1.0 : 0.45,
                                child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  GlassButton(
                                    onTap: () {
                                      if (!audioProvider.canControlSharedPlayback) return;
                                      HapticFeedback.lightImpact();
                                      final cur = audioProvider.songPositionNotifier.value;
                                      final target = cur - const Duration(seconds: 10);
                                      audioProvider.seekSong(target.isNegative ? Duration.zero : target);
                                    },
                                    width: 40,
                                    height: 40,
                                    isCircle: true,
                                    child: Center(
                                      child: Icon(Icons.replay_10_rounded, color: palette.secondaryText, size: 20),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  GlassButton(
                                    onTap: () {
                                      if (!audioProvider.canControlSharedPlayback) return;
                                      HapticFeedback.lightImpact();
                                      audioProvider.prevSong();
                                    },
                                    width: 48,
                                    height: 48,
                                    isCircle: true,
                                    child: Center(
                                      child: Icon(Icons.skip_previous_rounded, color: palette.primaryText, size: 26),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  GlassButton(
                                    onTap: () {
                                      if (!audioProvider.canControlSharedPlayback) return;
                                      HapticFeedback.mediumImpact();
                                      audioProvider.toggleSongPlay();
                                    },
                                    width: 62,
                                    height: 62,
                                    isCircle: true,
                                    tintColor: primaryBtnBg,
                                    borderColor: primaryBtnBg,
                                    child: Center(
                                      child: isBuffering
                                          ? SizedBox(
                                              width: 24,
                                              height: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2.2,
                                                color: primaryBtnFg,
                                              ),
                                            )
                                          : Icon(
                                              isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                              color: primaryBtnFg,
                                              size: 34,
                                            ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  GlassButton(
                                    onTap: () {
                                      if (!audioProvider.canControlSharedPlayback) return;
                                      HapticFeedback.lightImpact();
                                      audioProvider.nextSong();
                                    },
                                    width: 48,
                                    height: 48,
                                    isCircle: true,
                                    child: Center(
                                      child: Icon(Icons.skip_next_rounded, color: palette.primaryText, size: 26),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  GlassButton(
                                    onTap: () {
                                      if (!audioProvider.canControlSharedPlayback) return;
                                      HapticFeedback.lightImpact();
                                      final cur = audioProvider.songPositionNotifier.value;
                                      final maxDur = dur > Duration.zero ? dur : cur + const Duration(seconds: 10);
                                      final nextPos = cur + const Duration(seconds: 10);
                                      audioProvider.seekSong(nextPos > maxDur ? maxDur : nextPos);
                                    },
                                    width: 40,
                                    height: 40,
                                    isCircle: true,
                                    child: Center(
                                      child: Icon(Icons.forward_10_rounded, color: palette.secondaryText, size: 20),
                                    ),
                                  ),
                                ],
                              ),
                              ),
                              const SizedBox(height: 12),
                              ValueListenableBuilder<({String emoji, int seq})?>(
                                valueListenable: audioProvider.roomReactionNotifier,
                                builder: (context, react, _) {
                                  return Column(
                                    children: [
                                      if (react != null)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 6),
                                          child: TweenAnimationBuilder<double>(
                                            key: ValueKey('react_${react.seq}'),
                                            tween: Tween(begin: 0.7, end: 1.0),
                                            duration: const Duration(milliseconds: 260),
                                            curve: Curves.elasticOut,
                                            builder: (_, s, child) => Transform.scale(scale: s, child: child),
                                            child: Text(
                                              '${react.emoji} Vibe sent!',
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.bold,
                                                color: palette.accentColor,
                                              ),
                                            ),
                                          ),
                                        ),
                                      Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: ['❤️', '🔥', '🥹', '✨'].map((e) {
                                          return Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 6),
                                            child: GestureDetector(
                                              onTap: () {
                                                HapticFeedback.selectionClick();
                                                audioProvider.sendRoomReaction(e);
                                              },
                                              child: Container(
                                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                                decoration: BoxDecoration(
                                                  color: palette.subtleFillColor(isDark),
                                                  borderRadius: BorderRadius.circular(99),
                                                  border: Border.all(color: palette.crispBorderColor(isDark)),
                                                ),
                                                child: Text(e, style: const TextStyle(fontSize: 15)),
                                              ),
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Playback controller mode
                        Text(
                          'Who controls playback',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: palette.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: palette.flatSurfaceColor(isDark),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: palette.crispBorderColor(isDark)),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    audioProvider.setListenController('both');
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(vertical: 9),
                                    decoration: BoxDecoration(
                                      color: listenController == 'both'
                                          ? primaryBtnBg
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Both of us',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: listenController == 'both'
                                              ? primaryBtnFg
                                              : palette.secondaryText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: GestureDetector(
                                  onTap: () {
                                    HapticFeedback.selectionClick();
                                    audioProvider.setListenController('me');
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(vertical: 9),
                                    decoration: BoxDecoration(
                                      color: listenController == 'me'
                                          ? primaryBtnBg
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Center(
                                      child: Text(
                                        'Only me',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          color: listenController == 'me'
                                              ? primaryBtnFg
                                              : palette.secondaryText,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Up Next · Shared Queue Section Header
                        Row(
                          children: [
                            Text(
                              'Shared Queue',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: palette.primaryText,
                                letterSpacing: -0.3,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: palette.subtleFillColor(isDark),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: palette.crispBorderColor(isDark)),
                              ),
                              child: Text(
                                upcomingList.isEmpty ? '0' : '${upcomingList.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: palette.accentColor,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (upcomingList.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  HapticFeedback.mediumImpact();
                                  showDialog(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      backgroundColor: palette.flatSurfaceColor(isDark),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                      title: Text('Clear Queue?', style: TextStyle(color: palette.primaryText)),
                                      content: Text(
                                        'This will remove all upcoming songs from the shared queue on both phones.',
                                        style: TextStyle(color: palette.secondaryText),
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () => Navigator.pop(ctx),
                                          child: Text('Cancel', style: TextStyle(color: palette.secondaryText)),
                                        ),
                                        TextButton(
                                          onPressed: () {
                                            audioProvider.clearUpcomingQueue();
                                            Navigator.pop(ctx);
                                          },
                                          child: const Text('Clear', style: TextStyle(color: Color(0xFFF87171), fontWeight: FontWeight.bold)),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.clear_all_rounded, size: 14, color: Color(0xFFF87171)),
                                      SizedBox(width: 4),
                                      Text(
                                        'Clear',
                                        style: TextStyle(color: Color(0xFFF87171), fontSize: 11.5, fontWeight: FontWeight.w600),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Equal Width Action Buttons (Queue Playlist & Add Song)
                        Row(
                          children: [
                            Expanded(
                              child: GlassButton(
                                onTap: () => _showQueuePlaylistSheet(context, audioProvider),
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.playlist_add_rounded, size: 16, color: palette.accentColor),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Queue Playlist',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: palette.primaryText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: GlassButton(
                                onTap: () => YoutubeMusicSearchSheet.show(context),
                                tintColor: primaryBtnBg,
                                borderColor: primaryBtnBg,
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.add_rounded, size: 16, color: primaryBtnFg),
                                    const SizedBox(width: 4),
                                    Text(
                                      'Add Song',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: primaryBtnFg,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Upcoming Tracks List or Empty State
                        if (upcomingList.isEmpty)
                          GlassCard(
                            enableBlur: false,
                            padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 20),
                            child: Center(
                              child: Column(
                                children: [
                                  Icon(Icons.queue_music_rounded, color: palette.secondaryText.withValues(alpha: 0.4), size: 36),
                                  const SizedBox(height: 10),
                                  Text(
                                    'No other tracks in queue',
                                    style: TextStyle(color: palette.primaryText, fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'Add tracks or queue an entire playlist for continuous shared listening.',
                                    style: TextStyle(color: palette.secondaryText, fontSize: 12),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 14),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      GlassButton(
                                        onTap: () => _showQueuePlaylistSheet(context, audioProvider),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.playlist_play_rounded, size: 16, color: palette.accentColor),
                                            const SizedBox(width: 6),
                                            Text('Queue Playlist', style: TextStyle(color: palette.primaryText, fontSize: 12, fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      GlassButton(
                                        onTap: () => YoutubeMusicSearchSheet.show(context),
                                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.search_rounded, size: 16, color: palette.accentColor),
                                            const SizedBox(width: 6),
                                            Text('Search Songs', style: TextStyle(color: palette.primaryText, fontSize: 12, fontWeight: FontWeight.bold)),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          )
                        else ...[
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: upcomingList.length,
                            itemBuilder: (context, queueIndex) {
                              final song = upcomingList[queueIndex];
                              return Dismissible(
                                key: Key('queue_${song.id}_$queueIndex'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 20),
                                  margin: const EdgeInsets.only(bottom: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.red.withOpacity(0.8),
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: const Icon(Icons.delete_outline_rounded, color: Colors.white, size: 24),
                                ),
                                onDismissed: (_) {
                                  HapticFeedback.lightImpact();
                                  audioProvider.removeSongFromUpcoming(queueIndex);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Removed "${song.title}" from queue'),
                                      duration: const Duration(seconds: 1),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                },
                                child: Container(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: GlassCard(
                                    enableBlur: false,
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                    child: Row(
                                      children: [
                                        // Number indicator
                                        SizedBox(
                                          width: 22,
                                          child: Text(
                                            '${queueIndex + 1}',
                                            style: TextStyle(
                                              color: palette.secondaryText,
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                        // Thumbnail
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
                                        // Track title and artist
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
                                                  color: palette.primaryText,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                '${song.artist} · ${song.durationFormatted}',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11.5,
                                                  color: palette.secondaryText,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Remove track button
                                        IconButton(
                                          icon: Icon(Icons.close_rounded, color: palette.secondaryText, size: 20),
                                          tooltip: 'Remove from queue',
                                          onPressed: () {
                                            HapticFeedback.lightImpact();
                                            audioProvider.removeSongFromUpcoming(queueIndex);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Removed "${song.title}" from queue'),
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
                        ],

                        const SizedBox(height: 28),

                        // End session button
                        SizedBox(
                          width: double.infinity,
                          child: GlassButton(
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              audioProvider.endListenTogether();
                              Navigator.pop(context);
                            },
                            tintColor: Colors.red.withOpacity(0.12),
                            borderColor: const Color(0xFFF87171).withOpacity(0.5),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            child: const Center(
                              child: Text(
                                'End session',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFF87171),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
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

  Widget _buildAvatarCircle(String? avatarUrl, String fallbackInitial, Color borderTint) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: borderTint, width: 2),
        boxShadow: [
          BoxShadow(
            color: borderTint.withOpacity(0.35),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipOval(
        child: (avatarUrl != null && avatarUrl.isNotEmpty)
            ? CachedNetworkImage(
                imageUrl: avatarUrl,
                width: 48,
                height: 48,
                memCacheWidth: 150,
                fadeInDuration: Duration.zero,
                fadeOutDuration: Duration.zero,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _buildInitialFallback(fallbackInitial, borderTint),
              )
            : _buildInitialFallback(fallbackInitial, borderTint),
      ),
    );
  }

  Widget _buildInitialFallback(String initial, Color tint) {
    return Container(
      color: tint.withOpacity(0.25),
      child: Center(
        child: Text(
          initial,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: tint,
          ),
        ),
      ),
    );
  }
}
