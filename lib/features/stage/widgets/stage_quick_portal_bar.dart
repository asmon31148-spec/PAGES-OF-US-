import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../../watch_together/screens/watch_lobby_screen.dart';
import '../screens/touch_sanctuary_screen.dart';
import '../screens/daily_care_screen.dart';
import 'goal_tracker_modal.dart';
import 'stage_presence_view.dart';
import '../../music/screens/music_sanctuary_screen.dart';
import '../../dossier/screens/obsession_dossier_screen.dart';

class StageQuickPortalBar extends StatelessWidget {
  final VoidCallback? onNotesTap;

  const StageQuickPortalBar({
    super.key,
    this.onNotesTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = context.select<ThemeProvider, bool>((t) => t.isDark);
    final palette = context.select<ThemeProvider, dynamic>((t) => t.currentPalette);
    final isMusicPlaying = context.select<AudioProvider, bool>((a) => a.isPlaying);
    final isPartnerActive = context.select<StageProvider, bool>((s) => s.partnerTelemetry?.isDeviceUnlocked == true);
    final isGentleMode = context.select<StageProvider, bool>((s) => s.isGentleMode);

    final inkColor = palette.primaryText;
    final accent = palette.accentColor;
    final secondaryAccent = palette.iconColor;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              'YOUR DAILY RITUALS',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.7,
                color: accent,
              ),
            ),
          ),

          // 2x2 Bento Ritual Grid (PDF Screen #1)
          Row(
            children: [
              Expanded(
                child: _buildBentoTile(
                  context: context,
                  icon: Icons.spa_outlined,
                  title: 'Daily care',
                  subtitle: 'Wellness check-ins',
                  accent: secondaryAccent,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    DailyCareScreen.show(context);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildBentoTile(
                  context: context,
                  icon: Icons.edit_note_rounded,
                  title: 'Corkboard',
                  subtitle: 'Pin a daily note',
                  accent: accent,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    if (onNotesTap != null) {
                      onNotesTap!();
                    } else {
                      _showQuickNoteSheet(context, isDark);
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildBentoTile(
                  context: context,
                  icon: Icons.flag_outlined,
                  title: 'Milestones',
                  subtitle: 'Firsts & dreams',
                  accent: accent,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    GoalTrackerModal.show(context);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildBentoTile(
                  context: context,
                  icon: Icons.nightlight_outlined,
                  title: 'Quiet Shell',
                  subtitle: isGentleMode ? 'Active now' : 'Take a calm pause',
                  accent: secondaryAccent,
                  isDark: isDark,
                  isActive: isGentleMode,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    StagePresenceView.showGentleModeSheet(context);
                  },
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Quick Portals Strip (Cinema, Touch, Listen, Dossier)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              children: [
                _buildPortalPill(
                  icon: Icons.movie_filter_outlined,
                  label: 'Cinema',
                  inkColor: inkColor,
                  accent: accent,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WatchLobbyScreen()),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _buildPortalPill(
                  icon: Icons.front_hand_outlined,
                  label: 'Touch',
                  inkColor: inkColor,
                  accent: accent,
                  isDark: isDark,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TouchSanctuaryScreen()),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _buildPortalPill(
                  icon: Icons.headphones_outlined,
                  label: 'Listen',
                  inkColor: inkColor,
                  accent: accent,
                  isDark: isDark,
                  isActive: isMusicPlaying,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const MusicSanctuaryScreen()),
                    );
                  },
                ),
                const SizedBox(width: 8),
                _buildPortalPill(
                  icon: Icons.visibility_outlined,
                  label: 'Dossier',
                  inkColor: inkColor,
                  accent: accent,
                  isDark: isDark,
                  isActive: isPartnerActive,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const ObsessionDossierScreen()),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBentoTile({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color accent,
    required bool isDark,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    final palette = context.read<ThemeProvider>().currentPalette;
    return EditorialCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      radius: 18,
      borderColor: isActive ? accent.withValues(alpha: 0.5) : null,
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: isActive ? accent : palette.subtleFillColor(isDark),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: isActive ? accent : palette.crispBorderColor(isDark),
                width: 1,
              ),
            ),
            child: Icon(
              icon,
              size: 18,
              color: isActive ? palette.onAccentText : palette.primaryText,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: palette.secondaryText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPortalPill({
    required IconData icon,
    required String label,
    required Color inkColor,
    required Color accent,
    required bool isDark,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Material(
      color: isActive
          ? accent.withValues(alpha: isDark ? 0.22 : 0.12)
          : (isDark ? const Color(0xFF171319) : Colors.white),
      shape: StadiumBorder(
        side: BorderSide(
          color: isActive
              ? accent.withValues(alpha: 0.55)
              : (isDark ? Colors.white.withValues(alpha: 0.10) : Colors.black.withValues(alpha: 0.08)),
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: isActive ? accent : inkColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: isActive ? accent : inkColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showQuickNoteSheet(BuildContext context, bool isDark) {
    final authProvider = context.read<AuthProvider>();
    final stageProvider = context.read<StageProvider>();
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    final myExistingNote = user != null ? stageProvider.pinnedNotes[user.id]?.text : null;
    final otherNotes = stageProvider.pinnedNotes.entries.where((e) => e.key != user?.id);
    final partnerEntry = otherNotes.isNotEmpty ? otherNotes.first : null;
    final partnerExistingNote = (partner != null && stageProvider.pinnedNotes.containsKey(partner.id))
        ? stageProvider.pinnedNotes[partner.id]?.text
        : partnerEntry?.value.text;
    final partnerDisplayName = partner?.nickname ??
        (partnerEntry?.value.authorNickname.isNotEmpty == true
            ? partnerEntry!.value.authorNickname
            : 'Partner');

    final noteController = TextEditingController(text: myExistingNote ?? '');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final palette = ctx.read<ThemeProvider>().currentPalette;
        return StatefulBuilder(
          builder: (modalContext, setModalState) {
            return ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
              child: Container(
                  decoration: BoxDecoration(
                    color: palette.cardBackground,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                    border: Border(
                      top: BorderSide(
                        color: palette.crispBorderColor(isDark),
                        width: 1.0,
                      ),
                    ),
                  ),
                  padding: EdgeInsets.only(
                    left: 20,
                    right: 20,
                    top: 16,
                    bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Drag Handle
                        Center(
                          child: Container(
                            width: 40,
                            height: 4,
                            decoration: BoxDecoration(
                              color: palette.mutedTrackColor(isDark),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Title Header
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: palette.accentColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.edit_note_rounded, color: palette.accentColor, size: 22),
                            ),
                            const SizedBox(width: 10),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Daily Love Notes',
                                  style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 19,
                                    fontWeight: FontWeight.bold,
                                    color: palette.primaryText,
                                  ),
                                ),
                                Text(
                                  'Pinned on your sanctuary corkboard for each other',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 18),

                        // Partner's Note Card (if available)
                        if (partnerExistingNote?.isNotEmpty == true) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: palette.subtleFillColor(isDark),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: palette.accentColor.withValues(alpha: 0.30),
                                width: 1.0,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.favorite_outline_rounded, size: 14, color: palette.accentColor),
                                    const SizedBox(width: 6),
                                    Text(
                                      'From $partnerDisplayName',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: palette.accentColor,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SelectableText(
                                  partnerExistingNote!,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.45,
                                    color: palette.primaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],

                        // User's Note Field
                        Row(
                          children: [
                            Icon(Icons.edit_rounded, size: 14, color: palette.accentColor),
                            const SizedBox(width: 6),
                            Text(
                              'Your Note For $partnerDisplayName',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: palette.accentColor,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        TextField(
                          controller: noteController,
                          maxLines: 4,
                          minLines: 3,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: palette.primaryText,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Leave a sweet whisper or thought for $partnerDisplayName...',
                            hintStyle: TextStyle(
                              fontSize: 12.5,
                              color: palette.secondaryText,
                            ),
                            filled: true,
                            fillColor: palette.subtleFillColor(isDark),
                            contentPadding: const EdgeInsets.all(14),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.crispBorderColor(isDark)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.crispBorderColor(isDark)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide(color: palette.accentColor, width: 1.4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Action Buttons: Pin Note & Clear
                        Row(
                          children: [
                            if (myExistingNote?.isNotEmpty == true)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: TextButton.icon(
                                  onPressed: () async {
                                    HapticFeedback.lightImpact();
                                    if (space != null && user != null) {
                                      await stageProvider.savePinnedNote(space.id, user.id, user.nickname, '');
                                    }
                                    if (modalContext.mounted) {
                                      Navigator.pop(modalContext);
                                    }
                                  },
                                  icon: const Icon(Icons.delete_outline_rounded, size: 16, color: Colors.redAccent),
                                  label: const Text('Clear', style: TextStyle(color: Colors.redAccent, fontSize: 12.5)),
                                ),
                              ),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () async {
                                  HapticFeedback.mediumImpact();
                                  final text = noteController.text.trim();
                                  if (space != null && user != null) {
                                    await stageProvider.savePinnedNote(
                                      space.id,
                                      user.id,
                                      user.nickname,
                                      text,
                                    );
                                  }
                                  if (modalContext.mounted) {
                                    Navigator.pop(modalContext);
                                  }
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        text.isNotEmpty
                                            ? 'Pinned note saved for $partnerDisplayName! 📌'
                                            : 'Note cleared.',
                                      ),
                                      backgroundColor: palette.accentColor,
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.push_pin_rounded, size: 18),
                                label: const Text(
                                  'Pin Note to Corkboard',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: palette.accentColor,
                                  foregroundColor: palette.onAccentText,
                                  minimumSize: const Size.fromHeight(48),
                                  shape: const StadiumBorder(),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
            );
          },
        );
      },
    );
  }
}
