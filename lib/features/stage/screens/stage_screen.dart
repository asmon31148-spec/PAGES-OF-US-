import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../widgets/app_top_bar.dart';
import '../widgets/stage_atmosphere_card.dart';
import '../widgets/stage_presence_view.dart';
import '../widgets/stage_daily_sync_card.dart';
import '../widgets/stage_pinned_corkboard.dart';
import '../widgets/stage_memory_hero_card.dart';
import '../widgets/stage_daily_care_card.dart';
import '../widgets/stage_milestones_card.dart';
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
                  padding: const EdgeInsets.only(bottom: 108),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const EditorialHeader(
                        eyebrow: '01 / THE DAILY PAGE',
                        title: 'Today, with you',
                        padding: EdgeInsets.fromLTRB(20, 4, 20, 10),
                      ),
                      // Greeting & Anniversary Glass Pill Header
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: palette.flatSurfaceColor(isDark),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: palette.crispBorderColor(isDark),
                            width: 1.0,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formattedDate,
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: palette.secondaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  hasAnniversary
                                      ? 'Since ${parsedAnniversary != null ? DateFormat('MMM d, yyyy').format(parsedAnniversary) : stageProvider.anniversaryDate!}'
                                      : 'Tap to set anniversary ✎',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.primaryText,
                                  ),
                                ),
                              ],
                            ),
                            GestureDetector(
                              onTap: () => AnniversaryModal.show(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                                decoration: BoxDecoration(
                                  color: palette.accentColor.withValues(alpha: isDark ? 0.20 : 0.12),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: palette.accentColor.withValues(alpha: 0.35),
                                  ),
                                ),
                                child: Text(
                                  (hasAnniversary && authProvider.partner != null)
                                      ? 'Day ${stageProvider.daysTogether} ✦'
                                      : 'Set Date ✦',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Section 2: Partner Connection Status (Presence Avatars + Aura + Live Pulse Button)
                      StagePresenceView(
                        onOpenMoodModal: () => MoodAuraModal.show(context),
                        onOpenPairModal: () => PairingModal.show(context),
                        onOpenProfileModal: () => ProfileModal.show(context),
                      ),

                      // Sanctuary Quick Action Hub (Cinema, Touch, Listen, Notes)
                      const StageQuickPortalBar(),

                      // Section 1: Weather Status Atmosphere Card
                      const StageAtmosphereCard(),

                      // Section 2: Highlight Screen Section (Memory Spotlight Hero Deck & Voice Whisper)
                      StageMemoryHeroCard(
                        onGoToMemories: widget.onGoToMemories,
                        onSelectTab: widget.onSelectTab,
                      ),

                      // Section 3: Living Daily Care & Routine
                      const StageDailyCareCard(),

                      // Section 4: Milestones & Dreams
                      const StageMilestonesCard(),

                      // Section 6: Pinned Message Section
                      const StagePinnedCorkboard(),

                      // Section 7: Question & Answer Section
                      const StageDailySyncCard(),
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
