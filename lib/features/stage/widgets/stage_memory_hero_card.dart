import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/full_screen_video_player.dart';
import '../../../widgets/editorial_ui.dart';
import '../../../data/models/user_profile.dart';
import '../../../data/models/memory_item.dart';
import '../../../data/models/vault_item.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../providers/vault_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../providers/world_provider.dart';
import '../widgets/goal_tracker_modal.dart';

class SpotlightItem {
  final String tag;
  final IconData tagIcon;
  final Color tagColor;
  final String title;
  final String subtitle;
  final String badgeText;
  final String? imageUrl;
  final Widget? customVisual;
  final VoidCallback onTap;

  SpotlightItem({
    required this.tag,
    required this.tagIcon,
    required this.tagColor,
    required this.title,
    required this.subtitle,
    required this.badgeText,
    this.imageUrl,
    this.customVisual,
    required this.onTap,
  });
}

class StageMemoryHeroCard extends StatefulWidget {
  final VoidCallback onGoToMemories;
  final ValueChanged<int>? onSelectTab;

  const StageMemoryHeroCard({
    super.key,
    required this.onGoToMemories,
    this.onSelectTab,
  });

  @override
  State<StageMemoryHeroCard> createState() => _StageMemoryHeroCardState();
}

class _StageMemoryHeroCardState extends State<StageMemoryHeroCard> {
  late PageController _pageController;
  Timer? _autoTransitionTimer;
  int _currentIndex = 0;
  bool _isUserHolding = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _startAutoTransition();
  }

  void _startAutoTransition() {
    _autoTransitionTimer?.cancel();
    // Non-stop, smooth 6.5s interval transition across app features
    _autoTransitionTimer = Timer.periodic(const Duration(milliseconds: 6500), (timer) {
      if (!_isUserHolding && mounted && _pageController.hasClients) {
        _pageController.nextPage(
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _autoTransitionTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  List<SpotlightItem> _buildSpotlightFeed({
    required BuildContext context,
    required AuthProvider auth,
    required StageProvider stage,
    required VaultProvider vault,
    required MemoriesProvider memories,
    required WorldProvider world,
  }) {
    final List<SpotlightItem> items = [];
    final partner = auth.partner;
    final partnerName = partner?.nickname ?? 'Partner';

    // 1. VAULT UPDATE / TIMER (From Vaults)
    final timerVaults = vault.vaults.where((v) => v.accessMode == 'timer' && v.specialDate != null).toList();
    if (timerVaults.isNotEmpty) {
      final v = timerVaults.first;
      final days = v.daysRemaining;
      items.add(SpotlightItem(
        tag: 'VAULT COUNTDOWN',
        tagIcon: Icons.hourglass_top_rounded,
        tagColor: const Color(0xFFD4AF37),
        title: v.title,
        subtitle: days > 0
            ? 'Sealed by ${v.creatorName} · Opens automatically in $days days 🗝️'
            : 'Unlocks today in Our Vaults!',
        badgeText: 'Tap to view Vault ✦',
        imageUrl: v.coverImageUrl,
        onTap: () => widget.onSelectTab?.call(3), // Switch to Vault tab
      ));
    } else if (vault.vaults.isNotEmpty) {
      final v = vault.vaults.first;
      items.add(SpotlightItem(
        tag: 'OUR VAULTS',
        tagIcon: Icons.lock_outline_rounded,
        tagColor: const Color(0xFFD4AF37),
        title: v.title,
        subtitle: 'Preserved by ${v.creatorName} · ${v.totalMemoriesCount} ${v.totalMemoriesCount == 1 ? 'memory' : 'memories'} sealed inside',
        badgeText: 'Open Vault 🗝️',
        imageUrl: v.coverImageUrl,
        onTap: () => widget.onSelectTab?.call(3),
      ));
    }

    // 2. VIDEO SPOTLIGHT (From Memories)
    final videoMems = memories.memories.where((m) => m.mediaType == 'video' && m.mediaUrl.isNotEmpty).toList();
    if (videoMems.isNotEmpty) {
      final vid = videoMems.first;
      String thumb = (vid.coverUrl != null && vid.coverUrl!.isNotEmpty)
          ? vid.coverUrl!
          : vid.mediaUrl.replaceAll(RegExp(r'\.(mp4|mov|avi|wmv|webm|mkv)$', caseSensitive: false), '.jpg');
      if (vid.coverUrl == null && thumb.contains('/video/upload/')) {
        thumb = thumb.replaceAll('/video/upload/', '/video/upload/so_1,f_auto,q_auto/');
      }

      items.add(SpotlightItem(
        tag: 'VIDEO MEMORY REEL',
        tagIcon: Icons.videocam_rounded,
        tagColor: const Color(0xFFE57373),
        title: vid.title.isNotEmpty ? vid.title : 'Our Cinema Moment',
        subtitle: vid.caption.isNotEmpty ? vid.caption : 'A moving memory preserved together in time',
        badgeText: 'Watch Video ▶',
        imageUrl: thumb,
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => FullScreenVideoPlayer(
                videoUrl: vid.mediaUrl,
                videoParts: vid.mediaParts,
                title: vid.title.isNotEmpty ? vid.title : 'Our Memory',
                subtitle: vid.caption,
              ),
            ),
          );
        },
      ));
    }

    // 3. PHOTO MEMORY SLIDE (From Memories)
    final photoMems = memories.memories.where((m) => m.mediaType == 'photo' && m.mediaUrl.isNotEmpty).toList();
    if (photoMems.isNotEmpty) {
      final photo = photoMems.first;
      items.add(SpotlightItem(
        tag: 'CAPTURED MOMENT',
        tagIcon: Icons.photo_camera_back_rounded,
        tagColor: AppColors.rose,
        title: photo.title.isNotEmpty ? photo.title : 'Treasured Memory',
        subtitle: photo.caption.isNotEmpty ? photo.caption : '“Every little memory with you is my favorite view.”',
        badgeText: 'Open Gallery ✦',
        imageUrl: photo.mediaUrl,
        onTap: widget.onGoToMemories,
      ));
    }

    // 4. VOICE WHISPER HIGHLIGHT (From Memories)
    final voiceMems = memories.memories.where((m) => m.mediaType == 'audio' || (m.voiceUrl != null && m.voiceUrl!.isNotEmpty)).toList();
    if (voiceMems.isNotEmpty) {
      final voice = voiceMems.first;
      items.add(SpotlightItem(
        tag: 'VOICE WHISPER',
        tagIcon: Icons.graphic_eq_rounded,
        tagColor: const Color(0xFF81C784),
        title: voice.title.isNotEmpty ? voice.title : 'Audio Whisper',
        subtitle: 'Listen to the voice note preserved by ${voice.authorName}',
        badgeText: 'Listen Now 🎙️',
        imageUrl: voice.coverUrl,
        onTap: widget.onGoToMemories,
      ));
    }

    // 5. LIVE TETHER & LOCATION UPDATE (From World)
    final partnerWeather = world.partnerWeather;
    final partnerLocation = world.getUserLocation(partner?.id);
    final cityName = partnerLocation?.city ?? partnerLocation?.placeName ?? 'Distance';
    if (partnerWeather != null) {
      items.add(SpotlightItem(
        tag: 'LIVE TETHER',
        tagIcon: Icons.location_on_rounded,
        tagColor: const Color(0xFF64B5F6),
        title: '$partnerName in $cityName',
        subtitle: '${partnerWeather.temperature.round()}°C · ${partnerWeather.condition} · Connected together across distance',
        badgeText: 'Open World Map ✦',
        onTap: () => widget.onSelectTab?.call(1), // Switch to World tab
      ));
    } else if (partner != null && partner.thought != null && partner.thought!.isNotEmpty) {
      items.add(SpotlightItem(
        tag: 'PARTNER THOUGHT',
        tagIcon: Icons.auto_awesome,
        tagColor: const Color(0xFF64B5F6),
        title: partnerName,
        subtitle: '“${partner.thought}” · Connected in sanctuary',
        badgeText: 'Tethered ✦',
        onTap: () => widget.onSelectTab?.call(1),
      ));
    }

    // 6. PINNED NOTE (From Stage Corkboard)
    final notes = stage.pinnedNotes.values.where((n) => n.text.isNotEmpty).toList();
    if (notes.isNotEmpty) {
      final note = notes.first;
      items.add(SpotlightItem(
        tag: 'PINNED CORKBOARD NOTE',
        tagIcon: Icons.push_pin_rounded,
        tagColor: const Color(0xFFFFB74D),
        title: '“${note.text}”',
        subtitle: 'A sweet reminder pinned on the sanctuary corkboard',
        badgeText: 'Read Note 📌',
        onTap: () {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: isDark ? const Color(0xFF241B15) : const Color(0xFFFFF9F5),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.push_pin_rounded, color: Color(0xFFFFB74D), size: 22),
                  SizedBox(width: 8),
                  Text('Sanctuary Note 📌', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ],
              ),
              content: Text(
                '“${note.text}”',
                style: const TextStyle(fontSize: 15, fontStyle: FontStyle.italic, height: 1.4),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ],
            ),
          );
        },
      ));
    }

    // 7. GOAL & DREAM IN PROGRESS (From Goals)
    if (stage.goals.isNotEmpty) {
      final goal = stage.goals.first;
      items.add(SpotlightItem(
        tag: 'DREAM IN PROGRESS',
        tagIcon: Icons.stars_rounded,
        tagColor: const Color(0xFFBA68C8),
        title: goal.title,
        subtitle: goal.category.isNotEmpty ? '${goal.category} · A future we are building together' : 'A special milestone dream for two',
        badgeText: 'View Goals 🎯',
        onTap: () => GoalTrackerModal.show(context),
      ));
    }

    // 8. Fallback / Default Romance Slides if empty
    if (items.isEmpty) {
      items.add(SpotlightItem(
        tag: 'SANCTUARY REEL',
        tagIcon: Icons.favorite_rounded,
        tagColor: AppColors.rose,
        title: '“No matter how many places we go, this is still my favorite view.”',
        subtitle: 'A living diary of your photos, vaults, voice notes & milestones',
        badgeText: 'Add Moments ✦',
        onTap: widget.onGoToMemories,
      ));
      items.add(SpotlightItem(
        tag: 'VAULT TIMER',
        tagIcon: Icons.hourglass_top_rounded,
        tagColor: const Color(0xFFD4AF37),
        title: 'Our First Milestone Vault',
        subtitle: 'Lock confidential films, letters & secrets for special dates',
        badgeText: 'Create Vault 🗝️',
        onTap: () => widget.onSelectTab?.call(3),
      ));
    }

    return items;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark;
    final partner = context.select<AuthProvider, UserProfile?>((a) => a.partner);
    final vaultCount = context.select<VaultProvider, int>((v) => v.vaults.length);
    final memoryCount = context.select<MemoriesProvider, int>((m) => m.memories.length);
    final noteCount = context.select<StageProvider, int>((s) => s.pinnedNotes.length);
    final weatherCondition = context.select<WorldProvider, String?>((w) => w.partnerWeather?.condition);

    final auth = context.read<AuthProvider>();
    final stage = context.read<StageProvider>();
    final vault = context.read<VaultProvider>();
    final memories = context.read<MemoriesProvider>();
    final world = context.read<WorldProvider>();

    final feed = _buildSpotlightFeed(
      context: context,
      auth: auth,
      stage: stage,
      vault: vault,
      memories: memories,
      world: world,
    );

    return Container(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Row: Active Category Tag & "All Memories →"
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: (feed.isNotEmpty ? feed[_currentIndex % feed.length].tagColor : AppColors.rose).withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      feed.isNotEmpty ? feed[_currentIndex % feed.length].tagIcon : Icons.auto_awesome_rounded,
                      size: 11,
                      color: feed.isNotEmpty ? feed[_currentIndex % feed.length].tagColor : AppColors.rose,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      feed.isNotEmpty ? feed[_currentIndex % feed.length].tag : 'SANCTUARY REEL',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                        color: feed.isNotEmpty ? feed[_currentIndex % feed.length].tagColor : AppColors.rose,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: widget.onGoToMemories,
                child: const Text(
                  'Explore All →',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.sageLight,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Story-style mini progress ticks at top of the card
          if (feed.length > 1) ...[
            Row(
              children: List.generate(feed.length, (idx) {
                final isCurrent = (_currentIndex % feed.length) == idx;
                return Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: 2.5,
                    decoration: BoxDecoration(
                      color: isCurrent
                          ? (feed[idx].tagColor)
                          : (isDark ? Colors.white12 : Colors.black12),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                );
              }),
            ),
            const SizedBox(height: 10),
          ],

          // Living Reel Card Carousel (Hold to Pause, Tap to Action)
          GestureDetector(
            onLongPressStart: (_) => setState(() => _isUserHolding = true),
            onLongPressEnd: (_) => setState(() => _isUserHolding = false),
            child: SizedBox(
              height: 205,
              child: PageView.builder(
                controller: _pageController,
                itemCount: 10000, // Infinite smooth loop
                onPageChanged: (page) {
                  setState(() => _currentIndex = page % feed.length);
                },
                itemBuilder: (context, rawIndex) {
                  final item = feed[rawIndex % feed.length];
                  return _buildSpotlightCard(item, isDark);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpotlightCard(SpotlightItem item, bool isDark) {
    final hasImage = item.imageUrl != null && item.imageUrl!.isNotEmpty;

    final palette = context.watch<ThemeProvider>().currentPalette;
    final titleColor = hasImage ? Colors.white : palette.primaryText;
    final subColor = hasImage ? Colors.white.withValues(alpha: 0.88) : palette.secondaryText;
    final topTagBg = hasImage
        ? Colors.black.withValues(alpha: 0.42)
        : item.tagColor.withValues(alpha: isDark ? 0.22 : 0.14);
    final topTagBorder = hasImage
        ? Colors.white.withValues(alpha: 0.22)
        : item.tagColor.withValues(alpha: isDark ? 0.42 : 0.34);
    final topTagFg = hasImage ? Colors.white : palette.primaryText;
    final badgeBg = hasImage
        ? item.tagColor.withValues(alpha: 0.22)
        : item.tagColor.withValues(alpha: isDark ? 0.20 : 0.14);
    final badgeBorder = hasImage
        ? item.tagColor.withValues(alpha: 0.40)
        : item.tagColor.withValues(alpha: isDark ? 0.42 : 0.32);
    final badgeFg = hasImage ? Colors.white : palette.primaryText;
    final arrowFg = ThemePalette.contrastTextOn(item.tagColor);

    return GestureDetector(
      onTap: item.onTap,
      child: EditorialCard(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: EdgeInsets.zero,
        radius: 24,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 1. Vivid rounded hero photo or soft artistic backdrop
            if (hasImage) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: CachedNetworkImage(
                  imageUrl: item.imageUrl!,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: palette.subtleFillColor(isDark)),
                  errorWidget: (_, __, ___) => _buildArtisticBackdrop(item, isDark),
                ),
              ),
              Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(23),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.12),
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.72),
                    ],
                  ),
                ),
              ),
            ] else ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(23),
                child: _buildArtisticBackdrop(item, isDark),
              ),
            ],

            // Floating top tag + circular arrow button
            Positioned(
              top: 14,
              left: 14,
              right: 14,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: ShapeDecoration(
                      color: topTagBg,
                      shape: StadiumBorder(
                        side: BorderSide(color: topTagBorder),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          item.tagIcon,
                          size: 12,
                          color: hasImage ? Colors.white : item.tagColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          item.tag,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                            color: topTagFg,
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
                      color: hasImage
                          ? Colors.white.withValues(alpha: 0.92)
                          : palette.flatSurfaceColor(isDark),
                      border: hasImage
                          ? null
                          : Border.all(color: palette.crispBorderColor(isDark)),
                    ),
                    child: Icon(
                      Icons.arrow_outward_rounded,
                      size: 16,
                      color: hasImage ? const Color(0xFF1E171A) : palette.primaryText,
                    ),
                  ),
                ],
              ),
            ),

            // Bottom editorial serif title + caption + action pill
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                      color: titleColor,
                      height: 1.18,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: subColor,
                      height: 1.32,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
                        decoration: BoxDecoration(
                          color: badgeBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: badgeBorder, width: 0.9),
                        ),
                        child: Text(
                          item.badgeText,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: badgeFg,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: item.tagColor.withValues(alpha: isDark ? 0.90 : 0.88),
                        ),
                        child: Icon(
                          Icons.arrow_forward_rounded,
                          color: arrowFg,
                          size: 17,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArtisticBackdrop(SpotlightItem item, bool isDark) {
    final palette = context.read<ThemeProvider>().currentPalette;
    final tintBase = palette.flatSurfaceColor(isDark);
    final accentTint = item.tagColor;
    final bgTop = Color.alphaBlend(
      accentTint.withValues(alpha: isDark ? 0.16 : 0.12),
      tintBase,
    );
    final bgBottom = Color.alphaBlend(
      palette.accentColor.withValues(alpha: isDark ? 0.08 : 0.06),
      tintBase,
    );

    Widget graphic;
    switch (item.tag) {
      case 'VOICE WHISPER':
        graphic = _buildVoiceWhisperGraphic(accentTint);
        break;
      case 'LIVE TETHER':
      case 'PARTNER THOUGHT':
        graphic = _buildLiveTetherGraphic(accentTint);
        break;
      case 'DREAM IN PROGRESS':
        graphic = _buildDreamGraphic(accentTint);
        break;
      case 'PINNED CORKBOARD NOTE':
        graphic = _buildPinnedNoteGraphic(accentTint);
        break;
      case 'VAULT COUNTDOWN':
      case 'OUR VAULTS':
      case 'VAULT TIMER':
        graphic = _buildVaultGraphic(accentTint);
        break;
      default:
        graphic = _buildSanctuaryGraphic(accentTint);
        break;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(23),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [bgTop, bgBottom],
              ),
            ),
          ),
          graphic,
        ],
      ),
    );
  }

  Widget _buildVoiceWhisperGraphic(Color accentColor) {
    const barHeights = [14.0, 26.0, 42.0, 68.0, 50.0, 84.0, 58.0, 96.0, 72.0, 46.0, 28.0, 16.0];
    return Positioned(
      right: 14,
      top: 12,
      bottom: 12,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          for (int i = 0; i < barHeights.length; i++) ...[
            Container(
              width: 3.5,
              height: barHeights[i],
              decoration: BoxDecoration(
                color: accentColor.withValues(alpha: 0.30 + (barHeights[i] / 96.0) * 0.65),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            if (i < barHeights.length - 1) const SizedBox(width: 3.5),
          ],
        ],
      ),
    );
  }

  Widget _buildLiveTetherGraphic(Color accentColor) {
    return Positioned(
      right: -10,
      top: -10,
      bottom: -10,
      width: 140,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Concentric radar rings
          Container(
            width: 130,
            height: 130,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentColor.withValues(alpha: 0.14), width: 1.2),
            ),
          ),
          Container(
            width: 90,
            height: 90,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentColor.withValues(alpha: 0.22), width: 1.2),
            ),
          ),
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentColor.withValues(alpha: 0.38), width: 1.2),
              color: accentColor.withValues(alpha: 0.08),
            ),
          ),
          // Central tether pulse beacon
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accentColor,
            ),
          ),
          // Watermark compass
          Positioned(
            right: 25,
            child: Icon(
              Icons.explore_rounded,
              size: 72,
              color: accentColor.withValues(alpha: 0.14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDreamGraphic(Color accentColor) {
    return Positioned(
      right: -5,
      top: -10,
      bottom: -10,
      width: 135,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Dream halo rings
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentColor.withValues(alpha: 0.16), width: 1.2),
            ),
          ),
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: accentColor.withValues(alpha: 0.28), width: 1.2),
            ),
          ),
          // Star icon
          Icon(
            Icons.stars_rounded,
            size: 64,
            color: accentColor.withValues(alpha: 0.42),
          ),
          // Sparkle elements
          Positioned(
            top: 25,
            right: 20,
            child: Text(
              '✦',
              style: TextStyle(
                color: const Color(0xFFFFD54F).withValues(alpha: 0.85),
                fontSize: 18,
              ),
            ),
          ),
          Positioned(
            bottom: 25,
            right: 35,
            child: Text(
              '✨',
              style: TextStyle(
                fontSize: 16,
                color: Colors.white.withValues(alpha: 0.75),
              ),
            ),
          ),
          Positioned(
            top: 50,
            right: 85,
            child: Text(
              '⋆',
              style: TextStyle(
                color: accentColor.withValues(alpha: 0.75),
                fontSize: 20,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPinnedNoteGraphic(Color accentColor) {
    return Positioned(
      right: 14,
      top: 22,
      child: Icon(
        Icons.push_pin_rounded,
        size: 72,
        color: accentColor.withValues(alpha: 0.16),
      ),
    );
  }

  Widget _buildVaultGraphic(Color accentColor) {
    return Positioned(
      right: 14,
      top: 18,
      child: Icon(
        Icons.hourglass_top_rounded,
        size: 72,
        color: accentColor.withValues(alpha: 0.16),
      ),
    );
  }

  Widget _buildSanctuaryGraphic(Color accentColor) {
    return Positioned(
      right: 14,
      top: 20,
      child: Icon(
        Icons.favorite_rounded,
        size: 72,
        color: accentColor.withValues(alpha: 0.16),
      ),
    );
  }
}
