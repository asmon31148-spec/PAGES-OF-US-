import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../widgets/editorial_header.dart';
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

    final surfaceColor = palette.flatSurfaceColor(isDark);
    final borderColor = palette.crispBorderColor(isDark);
    final accent = palette.accentColor;
    final ink = palette.primaryText;
    final muted = palette.secondaryText;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          AppTopBar(
            title: 'Together',
            subtitle: 'Shared experiences',
            onOpenProfile: () => ProfileModal.show(context),
          ),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
              children: [
                // Editorial Header
                const EditorialHeader(
                  eyebrow: '05 / THINGS TO DO TOGETHER',
                  title: 'Make time for us',
                  subtitle:
                      'Cinema rooms, synchronized music, touch canvas & live partner care.',
                  padding: EdgeInsets.zero,
                ),
                const SizedBox(height: 20),

                // 1. Cinema for two
                _TogetherActionCard(
                  icon: Icons.movie_creation_outlined,
                  title: 'Cinema for two',
                  subtitle: 'Watch movies, clips & links in real-time sync',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: 'SYNC ROOM',
                  onTap: () => _push(context, const WatchLobbyScreen()),
                ),
                const SizedBox(height: 12),

                // 2. Listen Together
                _TogetherActionCard(
                  icon: Icons.headphones_outlined,
                  title: 'Listen Together',
                  subtitle: isPlaying && currentTrack != null
                      ? 'Playing: $currentTrack'
                      : 'Shared queue & real-time listening room',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: isPlaying ? 'LIVE' : null,
                  isBadgeHighlighted: isPlaying,
                  onTap: () => _push(context, const ListenTogetherScreen()),
                ),
                const SizedBox(height: 12),

                // 3. Touch Sanctuary
                _TogetherActionCard(
                  icon: Icons.touch_app_outlined,
                  title: 'Touch Sanctuary',
                  subtitle: 'Draw together, tap & send warm haptic touches',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const TouchSanctuaryScreen()),
                ),
                const SizedBox(height: 12),

                // 4. Music Sanctuary
                _TogetherActionCard(
                  icon: Icons.library_music_outlined,
                  title: 'Music Sanctuary',
                  subtitle: 'Curated playlists, saved tracks & ambient player',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  onTap: () => _push(context, const MusicSanctuaryScreen()),
                ),
                const SizedBox(height: 12),

                // 5. Partner Dossier
                _TogetherActionCard(
                  icon: Icons.visibility_outlined,
                  title: partnerName != null && partnerName.isNotEmpty
                      ? '$partnerName’s Dossier'
                      : 'Partner Dossier',
                  subtitle: 'Live presence, device state & daily route pulse',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
                  inkColor: ink,
                  mutedColor: muted,
                  isDark: isDark,
                  badgeText: isPartnerUnlocked ? 'ONLINE' : null,
                  isBadgeHighlighted: isPartnerUnlocked,
                  onTap: () => _push(context, const ObsessionDossierScreen()),
                ),
                const SizedBox(height: 12),

                // 6. Daily Care & Gentle Mode
                _TogetherActionCard(
                  icon: Icons.favorite_border_rounded,
                  title: 'Daily Care & Comfort',
                  subtitle: isGentleMode
                      ? 'Gentle Mode is active — soft check-ins enabled'
                      : 'Hydration, mood check-ins & gentle care nudges',
                  surfaceColor: surfaceColor,
                  borderColor: borderColor,
                  accentColor: accent,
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
  final Color surfaceColor;
  final Color borderColor;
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
    required this.surfaceColor,
    required this.borderColor,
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

    return Material(
      color: surfaceColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: borderColor, width: 1),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  size: 21,
                  color: accentColor,
                ),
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
                              fontSize: 15.5,
                              fontWeight: FontWeight.w600,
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
                            decoration: BoxDecoration(
                              color: isBadgeHighlighted
                                  ? accentColor.withValues(alpha: 0.16)
                                  : mutedColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              badgeText!,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.8,
                                color: isBadgeHighlighted
                                    ? accentColor
                                    : mutedColor,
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
                      style: TextStyle(
                        fontSize: 12.5,
                        color: mutedColor,
                      ),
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
        ),
      ),
    );
  }
}
