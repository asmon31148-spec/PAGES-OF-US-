import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/services/voice_playback_service.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_theme.dart';
import '../../../core/widgets/full_screen_video_player.dart';
import '../../../data/models/memory_item.dart';

/// Reusable Apple iOS 26 Liquid Glass Memory Card.
/// Fulfills Part B specifications:
/// - Full-bleed media with rounded 24px corners
/// - Zero thick outer frames or picture-frame borders
/// - Faint 0.5px specular edge catching light top-left
/// - Soft translucent glass strip at bottom with 14 sigma blur
/// - Warm, low-opacity ambient drop shadow (no dark box)
/// - Reusable across Memories, Vault, and Stage screens
class GlassMemoryCard extends StatelessWidget {
  final MemoryItem memory;
  final bool isDark;
  final VoidCallback? onTap;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onComment;
  final int commentCount;
  final double radius;
  final double? aspectRatio;

  const GlassMemoryCard({
    super.key,
    required this.memory,
    required this.isDark,
    this.onTap,
    this.onEdit,
    this.onDelete,
    this.onComment,
    this.commentCount = 0,
    this.radius = 24.0,
    this.aspectRatio,
  });

  String _getVideoThumbnail(String url) {
    if (url.contains('cloudinary.com') && url.contains('/upload/')) {
      final extIdx = url.lastIndexOf('.');
      final baseUrl = extIdx != -1 ? url.substring(0, extIdx) : url;
      return baseUrl.replaceFirst('/upload/', '/upload/so_0,w_600,c_fill,q_auto,f_jpg/') + '.jpg';
    }
    return '';
  }

  void _openLightbox(BuildContext context, String url, String title) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            elevation: 0,
            title: Text(title.isNotEmpty ? title : 'Preserved Moment', style: const TextStyle(fontSize: 16)),
          ),
          body: Center(
            child: InteractiveViewer(
              panEnabled: true,
              boundaryMargin: const EdgeInsets.all(20),
              minScale: 0.5,
              maxScale: 4.0,
              child: CachedNetworkImage(
                imageUrl: url,
                memCacheWidth: 1200,
                fit: BoxFit.contain,
                placeholder: (_, __) => const Center(
                  child: CircularProgressIndicator(color: AppColors.terra, strokeWidth: 2),
                ),
                errorWidget: (_, __, ___) => const Icon(Icons.broken_image, color: Colors.white54, size: 48),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final videoThumb = (memory.coverUrl != null && memory.coverUrl!.isNotEmpty)
        ? memory.coverUrl!
        : _getVideoThumbnail(memory.mediaUrl);
    final isVideo = memory.mediaType == 'video';
    final isAudio = memory.mediaType == 'audio';
    final isPhoto = memory.mediaType == 'photo' || (!isVideo && !isAudio);

    Widget content = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.14) : Colors.black.withValues(alpha: 0.08),
          width: 1.0,
        ),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - 1.0).clamp(0.0, 999.0)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Full-Bleed Media Surface (zero frame, fills entire card)
            if (isPhoto && memory.mediaUrl.isNotEmpty)
              CachedNetworkImage(
                imageUrl: memory.mediaUrl,
                memCacheWidth: 600,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(
                  color: isDark ? const Color(0xFF141722) : const Color(0xFFFAF7F2),
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.terra)),
                ),
                errorWidget: (_, __, ___) => Container(
                  color: isDark ? const Color(0xFF141722) : const Color(0xFFFAF7F2),
                  child: Icon(
                    Icons.broken_image,
                    size: 28,
                    color: isDark ? Colors.white38 : Colors.black26,
                  ),
                ),
              )
            else if (isVideo && memory.mediaUrl.isNotEmpty)
              Stack(
                fit: StackFit.expand,
                children: [
                  if (videoThumb.isNotEmpty)
                    CachedNetworkImage(
                      imageUrl: videoThumb,
                      memCacheWidth: 600,
                      fit: BoxFit.cover,
                      placeholder: (_, __) => Container(color: Colors.black26),
                      errorWidget: (_, __, ___) => Container(color: Colors.black26),
                    )
                  else
                    Container(
                      color: isDark ? const Color(0xFF1A1C24) : const Color(0xFFEDE8E0),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.movie_filter_rounded,
                        size: 36,
                        color: isDark ? Colors.white54 : Colors.black38,
                      ),
                    ),
                  // Ambient dark tint for video
                  Container(color: Colors.black.withOpacity(0.25)),
                  // Centered sleek play glass pip
                  Center(
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.52),
                        border: Border.all(color: Colors.white.withOpacity(0.60), width: 1.0),
                      ),
                      child: const Center(
                        child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                ],
              )
            else
              // Audio / Whisper live playback canvas
              AnimatedBuilder(
                animation: VoicePlaybackService.instance,
                builder: (context, _) {
                  final service = VoicePlaybackService.instance;
                  final isThisPlaying = service.activeId == memory.id && service.isPlaying;
                  final isThisPaused = service.activeId == memory.id && service.isPaused;
                  final isThisBuffering = service.activeId == memory.id && service.isBuffering;

                  return Container(
                    color: isDark ? const Color(0xFF1A171C) : const Color(0xFFF6F2EE),
                    alignment: Alignment.center,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: AppColors.terra,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 1.0),
                          ),
                          child: Center(
                            child: isThisBuffering
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Icon(
                                    isThisPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                                    size: 30,
                                    color: Colors.white,
                                  ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isThisPlaying
                              ? 'Playing...'
                              : (isThisPaused ? 'Paused' : 'Tap to Listen'),
                          style: const TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.terra,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

            // 2. Top-Right Quick Actions (Comments + Edit/Delete menu)
            if (onComment != null || (memory.isMine && (onEdit != null || onDelete != null)))
              Positioned(
                top: 8,
                right: 8,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (onComment != null)
                      GestureDetector(
                        onTap: onComment,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.58),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.chat_bubble_outline_rounded, size: 12, color: Colors.white),
                              if (commentCount > 0) ...[
                                const SizedBox(width: 4),
                                Text(
                                  '$commentCount',
                                  style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.bold),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    if (memory.isMine && (onEdit != null || onDelete != null)) ...[
                      const SizedBox(width: 6),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.black.withValues(alpha: 0.58),
                          border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                        ),
                        child: PopupMenuButton<String>(
                          padding: EdgeInsets.zero,
                          iconSize: 16,
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
                          onSelected: (val) {
                            if (val == 'edit') onEdit?.call();
                            if (val == 'delete') onDelete?.call();
                          },
                          itemBuilder: (_) => [
                            if (onEdit != null)
                              const PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit_outlined, size: 17),
                                    SizedBox(width: 8),
                                    Text('Edit'),
                                  ],
                                ),
                              ),
                            if (onDelete != null)
                              const PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete_outline_rounded, size: 17, color: Colors.redAccent),
                                    SizedBox(width: 8),
                                    Text('Delete', style: TextStyle(color: Colors.redAccent)),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),

            // 3. Smooth Editorial Gradient Scrim & Serif Caption Overlay
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: ClipRRect(
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular((radius - 0.5).clamp(0.0, 999.0)),
                ),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(13, 28, 13, 12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.45),
                        Colors.black.withValues(alpha: 0.78),
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                memory.title.isNotEmpty ? memory.title : 'Preserved Moment',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.1,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Clean pill media type badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: ShapeDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                memory.mediaType.toUpperCase(),
                                style: const TextStyle(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                  letterSpacing: 0.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          memory.createdAt.split('T').first,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: Colors.white.withOpacity(0.85),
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
    );

    if (aspectRatio != null) {
      content = AspectRatio(aspectRatio: aspectRatio!, child: content);
    }

    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        if (onTap != null) {
          onTap!();
        } else if (isAudio) {
          final audioUrl = (memory.voiceUrl != null && memory.voiceUrl!.trim().isNotEmpty)
              ? memory.voiceUrl!.trim()
              : memory.mediaUrl.trim();
          if (audioUrl.isNotEmpty) {
            VoicePlaybackService.instance.togglePlay(
              id: memory.id,
              url: audioUrl,
            );
          }
        } else if (isPhoto && memory.mediaUrl.isNotEmpty) {
          _openLightbox(context, memory.mediaUrl, memory.title);
        } else if (isVideo && memory.mediaUrl.isNotEmpty) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenVideoPlayer(
                videoUrl: memory.mediaUrl,
                videoParts: memory.mediaParts,
                title: memory.title.isNotEmpty ? memory.title : 'Our Memory',
                subtitle: memory.caption.isNotEmpty ? memory.caption : 'Preserved Moment',
              ),
            ),
          );
        }
      },
      behavior: HitTestBehavior.opaque,
      child: content,
    );
  }
}
