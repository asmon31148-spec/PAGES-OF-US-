import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../../widgets/sanctuary_voice_player.dart';

import '../../../core/services/media_upload_service.dart';
import '../../../core/services/audio_cache_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/full_screen_video_player.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../data/models/vault_item.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/vault_provider.dart';
import '../widgets/vault_emblem.dart';
import '../widgets/animated_vault_cover.dart';
import '../widgets/downloaded_music_picker_sheet.dart';
import '../../../core/services/youtube_music_service.dart';
import 'new_vault_screen.dart';

class VaultDetailScreen extends StatefulWidget {
  final VaultItem vault;
  final String spaceId;
  final String currentUserId;
  final String userNickname;
  final String partnerNickname;

  const VaultDetailScreen({
    super.key,
    required this.vault,
    required this.spaceId,
    required this.currentUserId,
    required this.userNickname,
    required this.partnerNickname,
  });

  @override
  State<VaultDetailScreen> createState() => _VaultDetailScreenState();
}

class _VaultDetailScreenState extends State<VaultDetailScreen> {
  late VaultItem _vault;

  bool _isMusicMuted = false;

  @override
  void initState() {
    super.initState();
    _vault = widget.vault;

    // Start background music smoothly on entering vault
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final vp = context.read<VaultProvider>();
      vp.startVaultMusic(_vault.backgroundSong);
    });

  }


  @override
  void dispose() {
    // Background music is stopped when exiting this screen
    // (Handled also in onWillPop / back arrow)
    super.dispose();
  }

  Future<void> _handleBack() async {
    await context.read<VaultProvider>().stopVaultMusic();
    if (mounted) Navigator.pop(context);
  }


  void _toggleMuteMusic() {
    final vp = context.read<VaultProvider>();
    if (_isMusicMuted) {
      vp.startVaultMusic(_vault.backgroundSong);
      setState(() => _isMusicMuted = false);
    } else {
      vp.stopVaultMusic();
      setState(() => _isMusicMuted = true);
    }
  }

  void _showMusicCustomizationSheet(BuildContext context) {
    bool isUploading = false;
    String? uploadStatusText;

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF13101A),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final audioProvider = ctx.watch<AudioProvider>();
            final currentSong = _vault.backgroundSong;

            final soundscapes = [
              {'key': 'lofi_sanctuary', 'name': 'Lo-Fi Sanctuary', 'icon': Icons.headphones_rounded, 'desc': 'Chill relaxing beats'},
              {'key': 'rain', 'name': 'Gentle Rain', 'icon': Icons.water_drop_outlined, 'desc': 'Cozy rainfall ambiance'},
              {'key': 'ocean', 'name': 'Ocean Waves', 'icon': Icons.waves_rounded, 'desc': 'Soothing rhythmic tide'},
              {'key': 'breeze', 'name': 'Night Breeze', 'icon': Icons.air_rounded, 'desc': 'Whispering evening wind'},
              {'key': 'fireplace', 'name': 'Warm Fireplace', 'icon': Icons.local_fire_department_outlined, 'desc': 'Crackling cozy embers'},
              {'key': 'birds', 'name': 'Morning Birds', 'icon': Icons.eco_outlined, 'desc': 'Peaceful dawn chorus'},
            ];

            Future<void> selectTrack(String trackKey) async {
              HapticFeedback.selectionClick();
              final updated = _vault.copyWith(backgroundSong: trackKey);
              setState(() => _vault = updated);
              setSheetState(() {});
              await context.read<VaultProvider>().updateVault(updated, widget.spaceId);
              if (mounted) {
                if (trackKey == 'none') {
                  await context.read<VaultProvider>().stopVaultMusic();
                  setState(() => _isMusicMuted = true);
                } else {
                  setState(() => _isMusicMuted = false);
                  await context.read<VaultProvider>().startVaultMusic(trackKey);
                }
              }
            }

            Future<void> setDownloadedTrackAsVaultMusic(YoutubeTrack track) async {
              if (track.localFilePath == null) return;
              final file = File(track.localFilePath!);
              setSheetState(() {
                isUploading = true;
                uploadStatusText = 'Setting "${track.title}"...';
              });

              try {
                final uploadRes = await MediaUploadService.uploadFile(
                  file,
                  folder: 'vault_music',
                );

                final updated = _vault.copyWith(backgroundSong: uploadRes.url);
                setState(() => _vault = updated);
                await context.read<VaultProvider>().updateVault(updated, widget.spaceId);

                if (mounted) {
                  setState(() => _isMusicMuted = false);
                  await context.read<VaultProvider>().startVaultMusic(uploadRes.url);
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Vault Theme Music set to: ${track.title} 🎵'),
                      backgroundColor: const Color(0xFF1F1B2C),
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  setSheetState(() => isUploading = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Failed to set theme song: $e')),
                  );
                }
              }
            }

            Future<void> pickAndUploadCustomMusic() async {
              try {
                final result = await FilePicker.platform.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: ['mp3', 'm4a', 'wav', 'aac', 'ogg', 'flac'],
                );

                if (result != null && result.files.single.path != null) {
                  final file = File(result.files.single.path!);
                  setSheetState(() {
                    isUploading = true;
                    uploadStatusText = 'Uploading ${result.files.single.name}...';
                  });

                  final uploadRes = await MediaUploadService.uploadFile(
                    file,
                    folder: 'vault_music',
                  );

                  final updated = _vault.copyWith(backgroundSong: uploadRes.url);
                  setState(() => _vault = updated);
                  await context.read<VaultProvider>().updateVault(updated, widget.spaceId);

                  if (mounted) {
                    setState(() => _isMusicMuted = false);
                    await context.read<VaultProvider>().startVaultMusic(uploadRes.url);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Soundtrack set to: ${result.files.single.name}'),
                        backgroundColor: const Color(0xFF1F1B2C),
                      ),
                    );
                  }

                  if (ctx.mounted) {
                    setSheetState(() {
                      isUploading = false;
                      uploadStatusText = null;
                    });
                  }
                }
              } catch (e) {
                if (ctx.mounted) {
                  setSheetState(() {
                    isUploading = false;
                    uploadStatusText = null;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Upload failed: $e'),
                      backgroundColor: Colors.redAccent,
                    ),
                  );
                }
              }
            }

            return Container(
              height: MediaQuery.of(context).size.height * 0.78,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Handle bar
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header
                  Row(
                    children: [
                      const Icon(Icons.music_note_rounded, color: Color(0xFFD4AF37), size: 22),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Text(
                          'Vault Soundtrack',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, color: Colors.white70),
                        onPressed: () => Navigator.pop(sheetCtx),
                      ),
                    ],
                  ),
                  Text(
                    'Pick a nature soundscape, couple playlist song, or upload your own song from device storage.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.6),
                      fontSize: 12.5,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 16),

                  Expanded(
                    child: ListView(
                      children: [
                        // --- 0. Select From In-App Downloaded Music ---
                        GestureDetector(
                          onTap: isUploading
                              ? null
                              : () async {
                                  final track = await DownloadedMusicPickerSheet.show(context);
                                  if (track != null) {
                                    await setDownloadedTrackAsVaultMusic(track);
                                  }
                                },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFE07A5F).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFE07A5F).withValues(alpha: 0.5),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE07A5F).withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.download_done_rounded,
                                    color: Color(0xFFE07A5F),
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'From Downloaded Music 🎵',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Pick any YouTube Music song you downloaded',
                                        style: TextStyle(
                                          color: Color(0xFF94A3B8),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right_rounded, color: Color(0xFFE07A5F), size: 20),
                              ],
                            ),
                          ),
                        ),

                        // --- 1. Upload Custom Audio from Device ---
                        GestureDetector(
                          onTap: isUploading ? null : pickAndUploadCustomMusic,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: const Color(0xFFD4AF37).withValues(alpha: 0.5),
                                width: 1.2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFD4AF37).withValues(alpha: 0.2),
                                    shape: BoxShape.circle,
                                  ),
                                  child: isUploading
                                      ? const SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Color(0xFFD4AF37),
                                          ),
                                        )
                                      : const Icon(
                                          Icons.file_upload_outlined,
                                          color: Color(0xFFD4AF37),
                                          size: 22,
                                        ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isUploading
                                            ? (uploadStatusText ?? 'Uploading track...')
                                            : 'Upload Any Music from Phone',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isUploading
                                            ? 'Saving to cloud & synchronizing...'
                                            : 'Select MP3, M4A, WAV, AAC from your device',
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.6),
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right_rounded,
                                  color: Color(0xFFD4AF37),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // --- 2. Ambient Soundscapes ---
                        Text(
                          'SANCTUARY AMBIENT SOUNDSCAPES',
                          style: TextStyle(
                            color: const Color(0xFFD4AF37).withValues(alpha: 0.8),
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 8),

                        ...soundscapes.map((sc) {
                          final isSelected = currentSong == sc['key'];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            decoration: BoxDecoration(
                              color: isSelected ? const Color(0xFFD4AF37).withValues(alpha: 0.12) : const Color(0xFF1E1A29),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSelected ? const Color(0xFFD4AF37) : Colors.white10,
                                width: isSelected ? 1.5 : 1,
                              ),
                            ),
                            child: ListTile(
                              onTap: () => selectTrack(sc['key'] as String),
                              dense: true,
                              leading: Icon(
                                sc['icon'] as IconData,
                                color: isSelected ? const Color(0xFFD4AF37) : Colors.white70,
                                size: 22,
                              ),
                              title: Text(
                                sc['name'] as String,
                                style: TextStyle(
                                  color: isSelected ? const Color(0xFFD4AF37) : Colors.white,
                                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                  fontSize: 13.5,
                                ),
                              ),
                              subtitle: Text(
                                sc['desc'] as String,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.5),
                                  fontSize: 11.5,
                                ),
                              ),
                              trailing: isSelected
                                  ? const Icon(Icons.check_circle_rounded, color: Color(0xFFD4AF37), size: 20)
                                  : null,
                            ),
                          );
                        }),

                        const SizedBox(height: 16),

                        // --- 3. Couple Playlist Songs ---
                        if (audioProvider.songs.isNotEmpty) ...[
                          Text(
                            "COUPLE'S PLAYLIST SONGS",
                            style: TextStyle(
                              color: const Color(0xFFD4AF37).withValues(alpha: 0.8),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 1.0,
                            ),
                          ),
                          const SizedBox(height: 8),

                          ...audioProvider.songs.map((song) {
                            final isSelected = currentSong == song.audioUrl;
                            return Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFD4AF37).withValues(alpha: 0.12) : const Color(0xFF1E1A29),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected ? const Color(0xFFD4AF37) : Colors.white10,
                                  width: isSelected ? 1.5 : 1,
                                ),
                              ),
                              child: ListTile(
                                onTap: () => selectTrack(song.audioUrl),
                                dense: true,
                                leading: const Icon(
                                  Icons.music_note_rounded,
                                  color: Colors.white70,
                                  size: 20,
                                ),
                                title: Text(
                                  song.title,
                                  style: TextStyle(
                                    color: isSelected ? const Color(0xFFD4AF37) : Colors.white,
                                    fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                    fontSize: 13.5,
                                  ),
                                ),
                                subtitle: Text(
                                  song.artist,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.5),
                                    fontSize: 11.5,
                                  ),
                                ),
                                trailing: isSelected
                                    ? const Icon(Icons.check_circle_rounded, color: Color(0xFFD4AF37), size: 20)
                                    : null,
                              ),
                            );
                          }),
                          const SizedBox(height: 16),
                        ],

                        // --- 4. Turn Off Music ---
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: currentSong == 'none' || currentSong == null || currentSong.isEmpty
                                ? const Color(0xFFE57373).withValues(alpha: 0.12)
                                : const Color(0xFF1E1A29),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: currentSong == 'none' || currentSong == null || currentSong.isEmpty
                                  ? const Color(0xFFE57373)
                                  : Colors.white10,
                              width: 1,
                            ),
                          ),
                          child: ListTile(
                            onTap: () => selectTrack('none'),
                            dense: true,
                            leading: const Icon(
                              Icons.volume_off_rounded,
                              color: Color(0xFFE57373),
                              size: 20,
                            ),
                            title: const Text(
                              'Turn Off Soundtrack (Silent Vault)',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              'Quiet reading without background music',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.5),
                                fontSize: 11.5,
                              ),
                            ),
                            trailing: (currentSong == 'none' || currentSong == null || currentSong.isEmpty)
                                ? const Icon(Icons.check_circle_rounded, color: Color(0xFFE57373), size: 20)
                                : null,
                          ),
                        ),
                      ],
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

  Widget _buildBackgroundMusicBanner(VaultProvider vp) {
    final track = _vault.backgroundSong;
    final hasMusic = track != null && track.isNotEmpty && track != 'none';
    final trackName = VaultProvider.getTrackDisplayName(track);
    final isPlaying = vp.isAudioPlaying && !_isMusicMuted;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        color: Colors.white.withValues(alpha: 0.08),
        border: Border.all(
          color: hasMusic ? const Color(0xFFD4AF37).withValues(alpha: 0.4) : Colors.white.withValues(alpha: 0.18),
          width: 1.0,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: hasMusic
                  ? const Color(0xFFD4AF37).withValues(alpha: 0.18)
                  : Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(
                color: hasMusic ? const Color(0xFFD4AF37).withValues(alpha: 0.5) : Colors.white24,
                width: 0.9,
              ),
            ),
            child: Icon(
              hasMusic
                  ? (isPlaying ? Icons.music_note_rounded : Icons.pause_rounded)
                  : Icons.music_off_outlined,
              color: hasMusic ? const Color(0xFFD4AF37) : Colors.white54,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BACKGROUND SOUNDTRACK',
                  style: TextStyle(
                    color: const Color(0xFFD4AF37).withValues(alpha: 0.9),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  trackName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (hasMusic) ...[
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              icon: Icon(
                _isMusicMuted || !vp.isAudioPlaying ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                color: const Color(0xFFD4AF37),
                size: 20,
              ),
              tooltip: _isMusicMuted ? 'Unmute' : 'Mute',
              onPressed: _toggleMuteMusic,
            ),
            const SizedBox(width: 4),
          ],
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              color: const Color(0xFFD4AF37).withValues(alpha: 0.16),
              border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.55), width: 1.0),
            ),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                foregroundColor: const Color(0xFFD4AF37),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                minimumSize: const Size(0, 32),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => _showMusicCustomizationSheet(context),
              child: const Text(
                'Change',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteVault() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF16141F),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Vault?', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Text(
          'Are you sure you want to permanently delete "${_vault.title}"? This cannot be undone.',
          style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 13.5, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE57373),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete Permanently'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await context.read<VaultProvider>().stopVaultMusic();
      final ok = await context.read<VaultProvider>().deleteVault(_vault.id, widget.spaceId);
      if (mounted) {
        if (ok) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('"${_vault.title}" deleted.'),
              backgroundColor: const Color(0xFF1F1B2C),
            ),
          );
          Navigator.pop(context, 'deleted');
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Only the creator can delete this vault or server unavailable.'),
              backgroundColor: Color(0xFF1F1B2C),
            ),
          );
        }
      }
    }
  }

  void _navigateToEdit() async {
    final updated = await Navigator.push<dynamic>(
      context,
      MaterialPageRoute(
        builder: (_) => NewVaultScreen(
          initialVault: _vault,
          spaceId: widget.spaceId,
          currentUserId: widget.currentUserId,
          userNickname: widget.userNickname,
          partnerNickname: widget.partnerNickname,
        ),
      ),
    );

    if (updated == 'deleted') {
      if (mounted) {
        await context.read<VaultProvider>().stopVaultMusic();
        Navigator.pop(context);
      }
    } else if (updated is VaultItem) {
      setState(() => _vault = updated);
      if (mounted) {
        context.read<VaultProvider>().startVaultMusic(_vault.backgroundSong);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final vp = context.watch<VaultProvider>();
    final themeProv = context.watch<ThemeProvider>();
    final isDark = themeProv.isDark;
    final palette = themeProv.currentPalette;
    final ink = palette.primaryText;
    final muted = palette.secondaryText;
    final accent = palette.accentColor;
    final surface = palette.flatSurfaceColor(isDark);
    final border = palette.crispBorderColor(isDark);

    final hasSeparateVideo = _vault.videoUrl != null &&
        _vault.videoUrl!.isNotEmpty &&
        _vault.coverImageUrl != null &&
        _vault.coverImageUrl!.isNotEmpty;
    final hasMoments = hasSeparateVideo || _vault.photoUrls.isNotEmpty;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleBack();
        }
      },
      child: SharedLivingThemeBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            backgroundColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              icon: Icon(Icons.arrow_back_ios_new_rounded, color: ink, size: 20),
              onPressed: _handleBack,
            ),
            actions: [
              IconButton(
                icon: Icon(
                  (_vault.backgroundSong == null ||
                          _vault.backgroundSong == 'none' ||
                          _isMusicMuted ||
                          !vp.isAudioPlaying)
                      ? Icons.volume_off_rounded
                      : Icons.volume_up_rounded,
                  color: accent,
                  size: 22,
                ),
                tooltip: _isMusicMuted || !vp.isAudioPlaying ? 'Play soundtrack' : 'Mute soundtrack',
                onPressed: _toggleMuteMusic,
              ),
              if (_vault.creatorId.isEmpty || _vault.creatorId == widget.currentUserId) ...[
                TextButton.icon(
                  onPressed: _navigateToEdit,
                  icon: Icon(Icons.edit_outlined, color: accent, size: 16),
                  label: Text(
                    'Edit',
                    style: TextStyle(
                      color: accent,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.delete_outline_rounded, color: Colors.redAccent.withValues(alpha: 0.85), size: 20),
                  tooltip: 'Delete vault',
                  onPressed: _confirmDeleteVault,
                ),
              ],
              const SizedBox(width: 4),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 6, 18, 40),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeroCard(
                  palette: palette,
                  isDark: isDark,
                  accent: accent,
                  border: border,
                ),
                if (_vault.voiceNoteUrl != null && _vault.voiceNoteUrl!.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  _buildVoiceNoteCard(
                    isDark: isDark,
                    surface: surface,
                    accent: accent,
                    border: border,
                  ),
                ],
                if (_vault.letter.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  _buildLetterCard(
                    isDark: isDark,
                    surface: surface,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                    border: border,
                  ),
                ],
                if (hasMoments) ...[
                  const SizedBox(height: 20),
                  _buildMomentsShowcase(
                    hasSeparateVideo: hasSeparateVideo,
                    isDark: isDark,
                    surface: surface,
                    ink: ink,
                    muted: muted,
                    accent: accent,
                    border: border,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, Color muted) {
    return Text(
      title,
      style: TextStyle(
        color: muted,
        fontSize: 10.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.2,
      ),
    );
  }

  Widget _buildHeroCard({
    required ThemePalette palette,
    required bool isDark,
    required Color accent,
    required Color border,
  }) {
    String subtitle = DateFormat('MMM d, yyyy').format(_vault.createdAt);
    if (_vault.accessMode == 'timer' && _vault.specialDate != null) {
      final days = _vault.daysRemaining;
      subtitle = '${DateFormat("MMM d, yyyy").format(_vault.specialDate!)} · ${days > 0 ? "$days days left" : "Opened"}';
    }

    final hasCover = _vault.coverImageUrl != null && _vault.coverImageUrl!.isNotEmpty;
    final isPreset = hasCover && AnimatedVaultCover.isPreset(_vault.coverImageUrl);

    return GestureDetector(
      onTap: (hasCover && !isPreset)
          ? () => _openFullScreenPhotos(context, [_vault.coverImageUrl!], 0)
          : null,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Color(_vault.colorValue),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: border, width: 1.0),
          boxShadow: isDark
              ? null
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 1.32,
              child: _buildHeroVisual(),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Colors.black.withValues(alpha: 0.12),
                        Colors.black.withValues(alpha: 0.72),
                      ],
                      stops: const [0.35, 0.65, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.24), width: 0.8),
                ),
                child: Text(
                  _vault.memoriesCountLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ),
            if (hasCover && !isPreset)
              Positioned(
                top: 12,
                right: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.22), width: 0.8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.zoom_in_rounded, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Zoom', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 14,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _vault.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontFamily: 'Georgia',
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '$subtitle · By ${_vault.creatorName}',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.86),
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroVisual() {
    // 1. If cover image is present, display it cleanly in all its glory (NEVER overlay video play icon!)
    if (_vault.coverImageUrl != null && _vault.coverImageUrl!.isNotEmpty) {
      if (AnimatedVaultCover.isPreset(_vault.coverImageUrl)) {
        return AnimatedVaultCover(coverToken: _vault.coverImageUrl!);
      }
      return CachedNetworkImage(
        imageUrl: _vault.coverImageUrl!,
        memCacheWidth: 800,
        fit: BoxFit.cover,
        placeholder: (_, __) => Container(
          color: Color(_vault.colorValue),
          child: const Center(
            child: CircularProgressIndicator(strokeWidth: 1.5, color: Color(0xFFD4AF37)),
          ),
        ),
        errorWidget: (_, __, ___) => Container(
          color: Color(_vault.colorValue),
          child: Center(
            child: VaultEmblem(shape: _vault.emblemShape, size: 70),
          ),
        ),
      );
    }

    // 2. If NO cover image is present, but video is present, display video player preview
    if (_vault.videoUrl != null && _vault.videoUrl!.isNotEmpty) {
      String videoThumb = '';
      if (_vault.videoUrl!.contains('cloudinary.com') || _vault.videoUrl!.contains('/video/upload/')) {
        videoThumb = _vault.videoUrl!.replaceAll(RegExp(r'\.(mp4|mov|avi|wmv|webm|mkv)$', caseSensitive: false), '.jpg');
        if (videoThumb.contains('/video/upload/')) {
          videoThumb = videoThumb.replaceAll('/video/upload/', '/video/upload/so_1,f_auto,q_auto/');
        }
      }

      return Stack(
        fit: StackFit.expand,
        children: [
          videoThumb.isNotEmpty
              ? CachedNetworkImage(
                  imageUrl: videoThumb,
                  memCacheWidth: 800,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: Colors.black54),
                  errorWidget: (_, __, ___) => Container(color: Colors.black54),
                )
              : Container(
                  color: const Color(0xFF1A141E),
                ),
          Container(
            color: Colors.black.withValues(alpha: 0.25),
          ),
          Center(
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FullScreenVideoPlayer(
                      videoUrl: _vault.videoUrl!,
                      title: _vault.title,
                    ),
                  ),
                );
              },
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.55),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.45),
                    width: 1.0,
                  ),
                ),
                child: const Center(
                  child: Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
                ),
              ),
            ),
          ),
        ],
      );
    }

    // 3. Default: High-resolution default cover
    return const AnimatedVaultCover(coverToken: 'preset:default_kitty');
  }

  Widget _buildMomentsShowcase({
    required bool hasSeparateVideo,
    required bool isDark,
    required Color surface,
    required Color ink,
    required Color muted,
    required Color accent,
    required Color border,
  }) {
    final totalItems = (hasSeparateVideo ? 1 : 0) + _vault.photoUrls.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionHeader('MOMENTS INSIDE', muted),
            Text(
              '$totalItems ${totalItems == 1 ? 'item' : 'items'}',
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (totalItems == 1)
          hasSeparateVideo
              ? _buildVideoReelTile(
                  width: double.infinity,
                  height: 220,
                  border: border,
                  accent: accent,
                )
              : _buildPhotoReelTile(
                  url: _vault.photoUrls.first,
                  index: 0,
                  width: double.infinity,
                  height: 280,
                  border: border,
                  surface: surface,
                )
        else
          SizedBox(
            height: 248,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: totalItems,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (context, idx) {
                if (hasSeparateVideo && idx == 0) {
                  return _buildVideoReelTile(
                    width: 210,
                    height: 248,
                    border: border,
                    accent: accent,
                  );
                }
                final photoIdx = hasSeparateVideo ? idx - 1 : idx;
                return _buildPhotoReelTile(
                  url: _vault.photoUrls[photoIdx],
                  index: photoIdx,
                  width: 200,
                  height: 248,
                  border: border,
                  surface: surface,
                );
              },
            ),
          ),
      ],
    );
  }

  Widget _buildVideoReelTile({
    required double width,
    required double height,
    required Color border,
    required Color accent,
  }) {
    String videoThumb = '';
    if (_vault.videoUrl!.contains('cloudinary.com') || _vault.videoUrl!.contains('/video/upload/')) {
      videoThumb = _vault.videoUrl!.replaceAll(RegExp(r'\.(mp4|mov|avi|wmv|webm|mkv)$', caseSensitive: false), '.jpg');
      if (videoThumb.contains('/video/upload/')) {
        videoThumb = videoThumb.replaceAll('/video/upload/', '/video/upload/so_1,f_auto,q_auto/');
      }
    }

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FullScreenVideoPlayer(
              videoUrl: _vault.videoUrl!,
              title: _vault.title,
            ),
          ),
        );
      },
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (videoThumb.isNotEmpty)
              CachedNetworkImage(
                imageUrl: videoThumb,
                memCacheWidth: 600,
                fit: BoxFit.cover,
                placeholder: (_, __) => Container(color: const Color(0xFF1A141E)),
                errorWidget: (_, __, ___) => Container(color: const Color(0xFF1A141E)),
              )
            else
              Container(color: const Color(0xFF1A141E)),
            Container(color: Colors.black.withValues(alpha: 0.28)),
            Center(
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.55),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.65), width: 1.2),
                ),
                child: const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
              ),
            ),
            Positioned(
              left: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.videocam_rounded, color: Colors.white, size: 12),
                    SizedBox(width: 4),
                    Text('Video', style: TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoReelTile({
    required String url,
    required int index,
    required double width,
    required double height,
    required Color border,
    required Color surface,
  }) {
    return GestureDetector(
      onTap: () => _openFullScreenPhotos(context, _vault.photoUrls, index),
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: border, width: 1.0),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImage(
              imageUrl: url,
              memCacheWidth: 800,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              placeholder: (_, __) => const Center(child: CircularProgressIndicator(strokeWidth: 1.8)),
              errorWidget: (_, __, ___) => const Center(child: Icon(Icons.broken_image_rounded, size: 32)),
            ),
            Positioned(
              right: 10,
              bottom: 10,
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.50),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.zoom_in_rounded, color: Colors.white, size: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLetterCard({
    required bool isDark,
    required Color surface,
    required Color ink,
    required Color muted,
    required Color accent,
    required Color border,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: surface,
        border: Border.all(color: border, width: 1.0),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.035),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: accent, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                'SEALED LETTER',
                style: TextStyle(
                  color: accent,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.2,
                ),
              ),
              const Spacer(),
              Text(
                DateFormat('MMM d, yyyy').format(_vault.createdAt),
                style: TextStyle(color: muted, fontSize: 11, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _vault.letter,
            style: TextStyle(
              fontFamily: 'Georgia',
              color: ink,
              fontSize: 15.5,
              height: 1.7,
              fontWeight: FontWeight.w400,
            ),
          ),
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              '— ${_vault.creatorName}',
              style: TextStyle(
                fontFamily: 'Georgia',
                color: muted,
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _openFullScreenPhotos(BuildContext context, List<String> urls, int initialIndex) {
    if (urls.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => _FullScreenPhotoGallery(
          urls: urls,
          initialIndex: initialIndex,
        ),
      ),
    );
  }

  Widget _buildVoiceNoteCard({
    required bool isDark,
    required Color surface,
    required Color accent,
    required Color border,
  }) {
    if (_vault.voiceNoteUrl == null || _vault.voiceNoteUrl!.isEmpty) {
      return const SizedBox.shrink();
    }
    return SanctuaryVoicePlayer(
      id: 'vault_${_vault.id}',
      audioUrl: _vault.voiceNoteUrl!,
      durationSeconds: _vault.voiceNoteDurationSeconds,
      isDark: isDark,
      customCardColor: surface,
      customAccentColor: accent,
      customBorderColor: border,
      ambientAudio: context.read<AudioProvider>(),
      onPlayStarted: () {
        context.read<VaultProvider>().stopVaultMusic();
      },
      onPlaybackCompleted: () {
        if (!_isMusicMuted && mounted) {
          context.read<VaultProvider>().startVaultMusic(_vault.backgroundSong);
        }
      },
    );
  }
}

/// Fullscreen zoomable photo gallery with pinch-to-zoom and swipe
class _FullScreenPhotoGallery extends StatefulWidget {
  final List<String> urls;
  final int initialIndex;

  const _FullScreenPhotoGallery({
    required this.urls,
    this.initialIndex = 0,
  });

  @override
  State<_FullScreenPhotoGallery> createState() => _FullScreenPhotoGalleryState();
}

class _FullScreenPhotoGalleryState extends State<_FullScreenPhotoGallery> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            PageView.builder(
              controller: _pageController,
              itemCount: widget.urls.length,
              onPageChanged: (idx) => setState(() => _currentIndex = idx),
              itemBuilder: (context, index) {
                return Center(
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: CachedNetworkImage(
                      imageUrl: widget.urls[index],
                      memCacheWidth: 1200,
                      fit: BoxFit.contain,
                      placeholder: (_, __) => const Center(
                        child: CircularProgressIndicator(color: Color(0xFFD4AF37)),
                      ),
                      errorWidget: (_, __, ___) => const Center(
                        child: Icon(Icons.broken_image_rounded, color: Colors.white24, size: 48),
                      ),
                    ),
                  ),
                );
              },
            ),

            // Top Bar: Back & Counter
            Positioned(
              top: 12,
              left: 16,
              right: 16,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white24),
                      ),
                      child: const Icon(Icons.close_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                  if (widget.urls.length > 1)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.6),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        '${_currentIndex + 1} / ${widget.urls.length}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
