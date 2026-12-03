import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../../providers/audio_provider.dart';
import '../../theme/glass_tokens.dart';
import '../../screens/now_playing_screen.dart';

/// Floating Apple iOS 26 Liquid Glass Mini Player
class GlassMiniPlayer extends StatelessWidget {
  const GlassMiniPlayer({super.key});

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioProvider>();
    if (audio.songs.isEmpty) return const SizedBox.shrink();
    final song = audio.currentSong;
    if (song.id == 'empty') return const SizedBox.shrink();

    final dur = audio.songDuration;

    return RepaintBoundary(
      child: GestureDetector(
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
        child: Container(
          margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.45),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color.alphaBlend(song.coverColor.withValues(alpha: 0.22), const Color(0xCC12141A)),
                      Color.alphaBlend(song.coverColor.withValues(alpha: 0.12), const Color(0xE00C0E13)),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16),
                    width: 1.0,
                  ),
                ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Content Row
                  Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      child: Row(
                        children: [
                          // Album Art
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
                                        color: song.coverColor,
                                        child: const Icon(Icons.music_note, color: Colors.white70, size: 22),
                                      ),
                                    )
                                  : Container(
                                      width: 44,
                                      height: 44,
                                      color: song.coverColor,
                                      child: const Icon(Icons.music_note, color: Colors.white70, size: 22),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Title and Artist
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  song.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  song.artist,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.white.withOpacity(0.65),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // Play / Pause Button
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              audio.toggleSongPlay();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                audio.isSongPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // Next Song Button
                          GestureDetector(
                            onTap: () {
                              HapticFeedback.lightImpact();
                              audio.nextSong();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.08),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.skip_next_rounded,
                                color: Colors.white70,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tiny Progress Bar at bottom of mini player
                    ValueListenableBuilder<Duration>(
                      valueListenable: audio.songPositionNotifier,
                      builder: (context, livePos, _) {
                        final progress = (dur.inMilliseconds > 0)
                            ? (livePos.inMilliseconds / dur.inMilliseconds).clamp(0.0, 1.0)
                            : 0.0;
                        return ClipRRect(
                          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 2.5,
                            backgroundColor: Colors.white.withValues(alpha: 0.08),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Color.lerp(song.coverColor, Colors.white, 0.28) ?? song.coverColor,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
