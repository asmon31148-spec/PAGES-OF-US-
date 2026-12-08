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

class TogetherScreen extends StatefulWidget {
  const TogetherScreen({super.key});

  @override
  State<TogetherScreen> createState() => _TogetherScreenState();
}

class _TogetherScreenState extends State<TogetherScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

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
                const SizedBox(height: 18),

                // Featured Hero Card: WATCH TOGETHER -> Cinema for two (with custom illustration)
                GestureDetector(
                  onTap: () => _push(context, const WatchLobbyScreen()),
                  child: Container(
                    height: 225,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: isDark
                          ? null
                          : [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.12),
                                blurRadius: 20,
                                offset: const Offset(0, 10),
                              ),
                            ],
                    ),
                    foregroundDecoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(
                        color: accent.withValues(alpha: 0.38),
                        width: 1.0,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(24),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                        Image.asset(
                          'assets/cinema_hero.jpg',
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        ),
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.18),
                                Colors.black.withValues(alpha: 0.42),
                                Colors.black.withValues(alpha: 0.84),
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
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: ShapeDecoration(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text(
                                      'WATCH TOGETHER',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        letterSpacing: 1.4,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    width: 36,
                                    height: 36,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.black.withValues(alpha: 0.40),
                                    ),
                                    child: const Icon(
                                      Icons.movie_creation_outlined,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                              const Spacer(),
                              const Text(
                                'Cinema for two',
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Start a private room or join your partner for synced movies & video calls.',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.35,
                                  color: Colors.white.withValues(alpha: 0.88),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 10,
                                ),
                                decoration: const ShapeDecoration(
                                  color: Colors.white,
                                  shape: StadiumBorder(),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.play_arrow_rounded,
                                      size: 18,
                                      color: isDark
                                          ? const Color(0xFF1E171A)
                                          : accent,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Open cinema',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                        color: isDark
                                            ? const Color(0xFF1E171A)
                                            : accent,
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

                const SizedBox(height: 14),

                // 2. Listen Together
                _TogetherActionCard(
                  icon: Icons.headphones_outlined,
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

class _TogetherActionCard extends StatelessWidget {
  final IconData icon;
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      radius: 20,
      child: Row(
        children: [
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
