import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/stage_atmosphere_card.dart';
import '../widgets/stage_presence_view.dart';
import '../widgets/stage_daily_sync_card.dart';
import '../widgets/stage_pinned_corkboard.dart';
import '../widgets/stage_memory_hero_card.dart';
import '../widgets/mood_aura_modal.dart';
import '../widgets/anniversary_modal.dart';
import '../widgets/profile_modal.dart';
import '../../auth/widgets/pairing_modal.dart';
import '../widgets/stage_quick_portal_bar.dart';
import '../../watch_together/screens/watch_lobby_screen.dart';
import '../../../core/services/update_service.dart';
import '../../../core/services/notification_service.dart';
import '../../music/widgets/glass/glass_ambient_background.dart';
import '../../music/widgets/glass/glass_card.dart';
import '../../../widgets/editorial_header.dart';
import '../../music/theme/glass_tokens.dart';

class StageScreen extends StatefulWidget {
  final VoidCallback onGoToMemories;
  final ValueChanged<int>? onSelectTab;

  const StageScreen({
    super.key,
    required this.onGoToMemories,
    this.onSelectTab,
  });

  @override
  State<StageScreen> createState() => _StageScreenState();
}

class _StageScreenState extends State<StageScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      if (auth.space != null && auth.user != null) {
        context.read<StageProvider>().initSpaceListeners(
              auth.space!.id,
              auth.user!.id,
              auth.partner?.id,
            );
        NotificationService.scheduleDailyLivingSanctuaryCadence(
          userNickname: auth.user!.nickname,
          partnerNickname: auth.partner?.nickname,
        );
      }

      // Check for App Updates in background
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          UpdateService.checkAndPrompt(context);
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final isDark = themeProvider.isDark;
    final palette = themeProvider.currentPalette;
    final stageProvider = context.watch<StageProvider>();
    final authProvider = context.watch<AuthProvider>();

    final formattedDate =
        DateFormat('EEEE, MMMM d').format(DateTime.now()).toUpperCase();

    final hasAnniversary = stageProvider.anniversaryDate != null &&
        stageProvider.anniversaryDate!.isNotEmpty;
    DateTime? parsedAnniversary;
    if (hasAnniversary) {
      parsedAnniversary = DateTime.tryParse(stageProvider.anniversaryDate!);
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top Bar
            AppTopBar(
              title: 'Pages of Us',
              showTouch: false,
              showMusic: true,
              onOpenProfile: () => ProfileModal.show(context),
            ),

            // Scrollable Content with Pull-To-Refresh
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  if (authProvider.user != null) {
                    await authProvider.refreshUserData(authProvider.user!.id);
                    final space = authProvider.space;
                    final user = authProvider.user;
                    final partner = authProvider.partner;
                    if (space != null && user != null && context.mounted) {
                      context.read<StageProvider>().initSpaceListeners(
                            space.id,
                            user.id,
                            partner?.id,
                          );
                    }
                  }
                },
                color: palette.accentColor,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.only(bottom: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clean Greeting & Anniversary Header matching refined editorial proportions
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 4, 20, 10),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Today, with you',
                                    style: TextStyle(
                                      fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
                                      fontSize: 20.5,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: -0.35,
                                      color: palette.primaryText,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    hasAnniversary
                                        ? '$formattedDate / Since ${parsedAnniversary != null ? DateFormat('MMM d, yyyy').format(parsedAnniversary) : stageProvider.anniversaryDate!}'
                                        : '$formattedDate / Tap to set anniversary ✎',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                      color: palette.secondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            ThemedDayBadge(
                              label: (hasAnniversary && authProvider.partner != null)
                                  ? 'Day ${stageProvider.daysTogether} ✦'
                                  : 'Set Date ✦',
                              onTap: () => AnniversaryModal.show(context),
                            ),
                          ],
                        ),
                      ),

                      // 1. Partner Connection Status (Presence Avatars + Aura + Live Pulse)
                      StagePresenceView(
                        onOpenMoodModal: () => MoodAuraModal.show(context),
                        onOpenPairModal: () => PairingModal.show(context),
                        onOpenProfileModal: () => ProfileModal.show(context),
                      ),

                      // 2. Today's Shared Question & Answer
                      const StageDailySyncCard(),

                      // 3. Pinned Love Notes
                      const StagePinnedCorkboard(),

                      // 4. Daily Rituals Bento & Quick Portals (Daily Care, Milestones, Cinema, Touch, Music)
                      const StageQuickPortalBar(),

                      // 5. Memory Spotlight Hero Deck & Voice Whisper
                      StageMemoryHeroCard(
                        onGoToMemories: widget.onGoToMemories,
                        onSelectTab: widget.onSelectTab,
                      ),

                      // 6. Partner Weather & Atmosphere
                      const StageAtmosphereCard(),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
