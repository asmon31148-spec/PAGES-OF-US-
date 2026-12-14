import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../widgets/editorial_header.dart';
import '../../../widgets/editorial_ui.dart';
import '../../stage/widgets/app_top_bar.dart';
import '../../stage/widgets/profile_modal.dart';
import '../../watch_together/screens/watch_lobby_screen.dart';
import '../../music/screens/listen_together_screen.dart';
import '../../music/screens/music_sanctuary_screen.dart';
import '../../stage/screens/touch_sanctuary_screen.dart';
import '../../stage/screens/daily_care_screen.dart';
import '../../dossier/screens/obsession_dossier_screen.dart';
import '../../games/screens/playroom_hub_screen.dart';

class TogetherScreen extends StatefulWidget {
  const TogetherScreen({super.key});

  @override
  State<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends State<TogetherScreen>
    with AutomaticKeepAliveClientMixin {
  final PageController _heroPageController = PageController(viewportFraction: 0.90);
  int _activeHeroIndex = 0;
  Timer? _autoSlideTimer;
  bool _isUserInteracting = false;
  static const int _heroCount = 7;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _autoSlideTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || _isUserInteracting || !_heroPageController.hasClients) return;
      final next = (_activeHeroIndex + 1) % _heroCount;
      _heroPageController.animateToPage(
        next,
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _autoSlideTimer?.cancel();
    _heroPageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette =
        context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);
    final isPlaying = context.select<AudioProvider, bool>((a) => a.isPlaying);
    final currentTrack =
        context.select<AudioProvider, String?>((a) => a.currentSong?.title);
    final partnerName = context.select<AuthProvider, String?>(
      (a) => a.partner?.nickname,
    );
    final isPartnerUnlocked = context.select<StageProvider, bool>(
      (s) => s.partnerTelemetry?.isDeviceUnlocked == true,
    );
    final isGentleMode =
        context.select<StageProvider, bool>((s) => s.isGentleMode);

    final accent = palette.accentColor;
    final ink = palette.primaryText;
    final muted = palette.secondaryText;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppTopBar(
            title: 'Pages of Us',
            subtitle: 'Shared experiences',
            onOpenProfile: () => ProfileModal.show(context),
          ),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
              children: [
                const EditorialHeader(
                  eyebrow: '05 / THINGS TO DO TOGETHER',
                  title: 'Make time for us',
                  subtitle: 'Pick something to share, wherever you are.',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 16),

                // Swipeable Illustrated Feature Carousel for all 6 Together experiences
                Builder(
                  builder: (context) {
                    final heroItems = <_TogetherFeatureSpec>[
                      _TogetherFeatureSpec(
                        eyebrow: 'WATCH TOGETHER',
                        title: 'Cinema for two',
                        subtitle: 'Start a private room or join your partner for synced movies & video calls.',
                        ctaLabel: 'Open cinema',
                        imageAsset: 'assets/cinema_hero.jpg',
                        icon: Icons.movie_creation_outlined,
                        accentColor: accent,
                        onTap: () => _push(context, const WatchLobbyScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'SHARED QUEUE',
                        title: 'Listen Together',
                        subtitle: isPlaying && currentTrack != null
                            ? 'Playing now: $currentTrack'
                            : 'Start a synced music room and vibe together in real time.',
                        ctaLabel: isPlaying ? 'Join session' : 'Start listening',
                        imageAsset: 'assets/listen_hero.jpg',
                        icon: Icons.headphones_outlined,
                        accentColor: isDark ? const Color(0xFF93C5FD) : const Color(0xFF0284C7),
                        badgeText: isPlaying ? 'LIVE' : null,
                        onTap: () => _push(context, const ListenTogetherScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'LIVE CONNECTION',
                        title: 'Touch Sanctuary',
                        subtitle: 'Send a kiss, draw on shared canvas, or send a live heartbeat pulse.',
                        ctaLabel: 'Open touch',
                        imageAsset: 'assets/touch_hero.jpg',
                        icon: Icons.touch_app_outlined,
                        accentColor: isDark ? const Color(0xFFFDA4AF) : const Color(0xFFE11D48),
                        onTap: () => _push(context, const TouchSanctuaryScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'YOUR SOUNDTRACK',
                        title: 'Music Sanctuary',
                        subtitle: 'Songs, playlists, offline library & calming atmosphere mixer.',
                        ctaLabel: 'Open music',
                        imageAsset: 'assets/music_hero.jpg',
                        icon: Icons.library_music_outlined,
                        accentColor: isDark ? const Color(0xFFD8B4FE) : const Color(0xFF7C3AED),
                        onTap: () => _push(context, const MusicSanctuaryScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'EYES ON YOU',
                        title: partnerName != null && partnerName.isNotEmpty
                            ? '$partnerName’s Dossier'
                            : 'Partner Dossier',
                        subtitle: 'See shared live signals, route history & send secret whispers.',
                        ctaLabel: 'Open dossier',
                        imageAsset: 'assets/dossier_hero.jpg',
                        icon: Icons.visibility_outlined,
                        accentColor: isDark ? const Color(0xFF6EE7B7) : const Color(0xFF059669),
                        badgeText: isPartnerUnlocked ? 'ONLINE' : null,
                        onTap: () => _push(context, const ObsessionDossierScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'GENTLE ROUTINE',
                        title: 'Daily Care & Comfort',
                        subtitle: isGentleMode
                            ? 'Gentle Mode is active — soft check-ins enabled'
                            : 'Hydration, mood check-ins & gentle caring nudges.',
                        ctaLabel: 'Open care',
                        imageAsset: 'assets/care_hero.jpg',
                        icon: Icons.favorite_border_rounded,
                        accentColor: isDark ? const Color(0xFFFCD34D) : const Color(0xFFD97706),
                        badgeText: isGentleMode ? 'GENTLE' : null,
                        onTap: () => _push(context, const DailyCareScreen()),
                      ),
                      _TogetherFeatureSpec(
                        eyebrow: 'PLAY TOGETHER',
                        title: 'Our Playroom',
                        subtitle: 'Strategy duels, hidden-info heists & cooperative word play.',
                        ctaLabel: 'Open playroom',
                        imageAsset: 'assets/playroom_hero.jpg',
                        icon: Icons.casino_outlined,
                        accentColor: accent,
                        onTap: () => _push(context, const PlayroomHubScreen()),
                      ),
                    ];

                    return Column(
                      children: [
                        SizedBox(
                          height: 230,
                          child: Listener(
                            onPointerDown: (_) => _isUserInteracting = true,
                            onPointerUp: (_) => _isUserInteracting = false,
                            onPointerCancel: (_) => _isUserInteracting = false,
                            child: PageView.builder(
                              controller: _heroPageController,
                              padEnds: false,
                              itemCount: heroItems.length,
                              onPageChanged: (idx) => setState(() => _activeHeroIndex = idx),
                              itemBuilder: (context, idx) {
                                final item = heroItems[idx];
                                return Padding(
                                  padding: EdgeInsets.only(right: idx == heroItems.length - 1 ? 0 : 12),
                                  child: _TogetherHeroSlideCard(
                                    spec: item,
                                    isDark: isDark,
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: List.generate(heroItems.length, (i) {
                            final isCurrent = i == _activeHeroIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              margin: const EdgeInsets.symmetric(horizontal: 3.5),
                              width: isCurrent ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: isCurrent
                                    ? accent
                                    : palette.mutedTrackColor(isDark),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            );
                          }),
                        ),
                      ],
                    );
                  },
                ),

                const SizedBox(height: 18),

                // Quick-access list with matching illustrated thumbnails
                _TogetherActionCard(
                  icon: Icons.movie_creation_outlined,
                  imageAsset: 'assets/cinema_hero.jpg',
                  title: 'Cinema for two',
                  subtitle: 'Private room for synced movies & video calls.',
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const WatchLobbyScreen()),
                ),
                const SizedBox(height: 11),

                // 2. Listen Together
                _TogetherActionCard(
                  icon: Icons.headphones_outlined,
                  imageAsset: 'assets/listen_hero.jpg',
                  title: 'Listen Together',
                  subtitle: isPlaying && currentTrack != null
                      ? 'Playing: $currentTrack'
                      : 'Start a shared queue and listen in sync.',
                  accentColor: isDark
                      ? const Color(0xFF38BDF8)
                      : const Color(0xFF0284C7),
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: isPlaying ? 'LIVE' : null,
                  isBadgeHighlighted: isPlaying,
                  onTap: () => _push(context, const ListenTogetherScreen()),
                ),
                const SizedBox(height: 11),

                // 3. Touch Sanctuary
                _TogetherActionCard(
                  icon: Icons.touch_app_outlined,
                  imageAsset: 'assets/touch_hero.jpg',
                  title: 'Touch Sanctuary',
                  subtitle: 'Send a kiss, draw, or share a live pulse.',
                  accentColor: isDark
                      ? const Color(0xFFFB7185)
                      : const Color(0xFFE11D48),
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const TouchSanctuaryScreen()),
                ),
                const SizedBox(height: 11),

                // 4. Music Sanctuary
                _TogetherActionCard(
                  icon: Icons.library_music_outlined,
                  imageAsset: 'assets/music_hero.jpg',
                  title: 'Music Sanctuary',
                  subtitle: 'Songs, playlists, offline music & atmosphere mixer.',
                  accentColor: isDark
                      ? const Color(0xFFA78BFA)
                      : const Color(0xFF7C3AED),
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const MusicSanctuaryScreen()),
                ),
                const SizedBox(height: 11),

                // 5. Partner Dossier
                _TogetherActionCard(
                  icon: Icons.visibility_outlined,
                  imageAsset: 'assets/dossier_hero.jpg',
                  title: partnerName != null && partnerName.isNotEmpty
                      ? '$partnerName’s Dossier'
                      : 'Partner Dossier',
                  subtitle: 'See shared signals, route & send a whisper.',
                  accentColor: isDark
                      ? const Color(0xFF34D399)
                      : const Color(0xFF059669),
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: isPartnerUnlocked ? 'ONLINE' : null,
                  isBadgeHighlighted: isPartnerUnlocked,
                  onTap: () => _push(context, const ObsessionDossierScreen()),
                ),
                const SizedBox(height: 11),

                // 6. Daily Care & Gentle Mode
                _TogetherActionCard(
                  icon: Icons.favorite_border_rounded,
                  imageAsset: 'assets/care_hero.jpg',
                  title: 'Daily Care & Comfort',
                  subtitle: isGentleMode
                      ? 'Gentle Mode is active — soft check-ins enabled'
                      : 'Hydration, mood check-ins & gentle care nudges.',
                  accentColor: isDark
                      ? const Color(0xFFFBBF24)
                      : const Color(0xFFD97706),
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: isGentleMode ? 'GENTLE' : null,
                  isBadgeHighlighted: isGentleMode,
                  onTap: () => _push(context, const DailyCareScreen()),
                ),
                const SizedBox(height: 11),

                // 7. Our Playroom (Games)
                _TogetherActionCard(
                  icon: Icons.casino_outlined,
                  imageAsset: 'assets/playroom_thumb.jpg',
                  title: 'Our Playroom',
                  subtitle: 'Games, duels and little rivalries',
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const PlayroomHubScreen()),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _push(BuildContext context, Widget screen) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }
}

class _TogetherFeatureSpec {
  final String eyebrow;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final String imageAsset;
  final IconData icon;
  final Color accentColor;
  final String? badgeText;
  final VoidCallback onTap;

  const _TogetherFeatureSpec({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.imageAsset,
    required this.icon,
    required this.accentColor,
    this.badgeText,
    required this.onTap,
  });
}

class _TogetherHeroSlideCard extends StatelessWidget {
  final _TogetherFeatureSpec spec;
  final bool isDark;

  const _TogetherHeroSlideCard({
    required this.spec,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.select<ThemeProvider, ThemePalette>((t) => t.currentPalette);
    final stitched = palette.useStitchedBorder;

    return TactileTap(
      onTap: spec.onTap,
      child: CustomPaint(
        foregroundPainter: stitched
            ? StitchedBorderPainter(
                color: palette.crispBorderColor(isDark).withValues(alpha: 0.8),
                radius: 24,
              )
            : null,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.38 : 0.10),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: palette.crispBorderColor(isDark),
              width: 1.0,
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                spec.imageAsset,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                cacheWidth: 640,
                filterQuality: FilterQuality.medium,
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withValues(alpha: 0.16),
                      Colors.black.withValues(alpha: 0.44),
                      Colors.black.withValues(alpha: 0.86),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: ShapeDecoration(
                                color: Colors.black.withValues(alpha: 0.48),
                                shape: const StadiumBorder(),
                              ),
                              child: Text(
                                spec.eyebrow,
                                style: const TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.3,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            if (spec.badgeText != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                                decoration: ShapeDecoration(
                                  color: spec.accentColor,
                                  shape: const StadiumBorder(),
                                ),
                                child: Text(
                                  spec.badgeText!,
                                  style: const TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                    color: Color(0xFF14161D),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.black.withValues(alpha: 0.45),
                          ),
                          child: Icon(spec.icon, size: 18, color: Colors.white),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(
                      spec.title,
                      style: const TextStyle(
                        fontFamily: 'serif',
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: -0.4,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      spec.subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: Colors.white.withValues(alpha: 0.90),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                      decoration: const ShapeDecoration(
                        color: Colors.white,
                        shape: StadiumBorder(),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: const Color(0xFF181A22),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            spec.ctaLabel,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF181A22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

class _TogetherActionCard extends StatelessWidget {
  final IconData icon;
  final String? imageAsset;
  final String title;
  final String subtitle;
  final Color accentColor;
  final Color inkColor;
  final Color mutedColor;
  final bool isDark;
  final String? badgeText;
  final bool isBadgeHighlighted;
  final VoidCallback onTap;

  const _TogetherActionCard({
    required this.icon,
    this.imageAsset,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    required this.inkColor,
    required this.mutedColor,
    required this.isDark,
    this.badgeText,
    this.isBadgeHighlighted = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final iconBg = accentColor.withValues(alpha: isDark ? 0.14 : 0.09);

    return EditorialCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      radius: 20,
      child: Row(
        children: [
          if (imageAsset != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: SizedBox(
                width: 48,
                height: 48,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(
                      imageAsset!,
                      fit: BoxFit.cover,
                      cacheWidth: 160,
                    ),
                    Container(color: Colors.black.withValues(alpha: 0.25)),
                    Icon(icon, size: 20, color: Colors.white),
                  ],
                ),
              ),
            )
          else
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(icon, size: 21, color: accentColor),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 16.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.2,
                          color: inkColor,
                        ),
                      ),
                    ),
                    if (badgeText != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: ShapeDecoration(
                          color: isBadgeHighlighted
                              ? accentColor.withValues(alpha: 0.16)
                              : mutedColor.withValues(alpha: 0.12),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(
                          badgeText!,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.8,
                            color: isBadgeHighlighted ? accentColor : mutedColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: mutedColor),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: mutedColor.withValues(alpha: 0.7),
          ),
        ],
      ),
    );
  }
}
