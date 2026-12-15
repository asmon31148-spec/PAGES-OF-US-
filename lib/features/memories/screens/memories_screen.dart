import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/services/voice_playback_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/memory_item.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_segment_control.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_button.dart';
import '../../stage/widgets/app_top_bar.dart';
import '../../stage/widgets/profile_modal.dart';
import '../widgets/memory_stack_view.dart';
import '../widgets/letterbox_subview.dart';
import '../widgets/timeline_subview.dart';
import '../../../widgets/editorial_header.dart';
import '../widgets/add_memory_dialog.dart';

class MemoriesScreen extends StatefulWidget {
  const MemoriesScreen({super.key});

  @override
  State<MemoriesScreen> createState() => _MemoriesScreenState();
}

class _MemoriesScreenState extends State<MemoriesScreen> {
  int _selectedSegment = 0; // 0: Captured, 1: Letterbox, 2: Timeline
  bool _dismissedOnThisDay = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final auth = context.read<AuthProvider>();
      final spaceId = auth.effectiveSpaceId;
      final user = auth.user;
      if (spaceId != null && spaceId.isNotEmpty && user != null) {
        context.read<MemoriesProvider>().initMemoriesSync(
              spaceId: spaceId,
              currentUserId: user.id,
              currentUserNickname: user.nickname,
              partnerId: auth.effectivePartnerId,
              partnerNickname: auth.effectivePartnerNickname,
            );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final memoriesProvider = context.read<MemoriesProvider>();
    final palette = context.watch<ThemeProvider>().currentPalette;
    final pendingTab = context.select<MemoriesProvider, int?>((m) => m.pendingRouteSubTab);
    if (pendingTab != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final tab = context.read<MemoriesProvider>().consumePendingSubTab();
        if (mounted && tab != null && tab != _selectedSegment) {
          setState(() => _selectedSegment = tab);
        }
      });
    }

    final user = authProvider.user;
    final spaceId = authProvider.effectiveSpaceId ?? '';

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
          child: Column(
            children: [
              // Top Bar
              AppTopBar(
                title: 'Pages of Us',
                subtitle: 'Moments, letters & keepsakes',
                onOpenProfile: () => ProfileModal.show(context),
              ),

              const Align(
                alignment: Alignment.centerLeft,
                child: EditorialHeader(
                  eyebrow: '03 / THE SHARED ARCHIVE',
                  title: 'Our library',
                  padding: EdgeInsets.fromLTRB(20, 2, 20, 10),
                ),
              ),

              // True Apple Liquid Glass Segment Control
              LiquidGlassSegmentControl(
                selectedIndex: _selectedSegment,
                segments: const ['Captured 📷', 'Letterbox ✉️', 'Journey 🌿'],
                onSegmentSelected: (index) {
                  setState(() => _selectedSegment = index);
                },
              ),

              // Scrollable Content
              Expanded(
                child: RefreshIndicator(
                  color: palette.accentColor,
                  onRefresh: () async {
                    if (spaceId.isNotEmpty && user != null) {
                      await memoriesProvider.initMemoriesSync(
                        spaceId: spaceId,
                        currentUserId: user.id,
                        currentUserNickname: user.nickname,
                        partnerId: authProvider.effectivePartnerId,
                        partnerNickname: authProvider.effectivePartnerNickname,
                      );
                    }
                  },
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.only(bottom: 120),
                    child: _selectedSegment == 0
                        ? Column(
                            children: [
                              if (!_dismissedOnThisDay)
                                _buildOnThisDayBanner(context, palette),
                              MemoryStackView(spaceId: spaceId),
                            ],
                          )
                        : _selectedSegment == 1
                            ? const LetterboxSubview()
                            : const TimelineSubview(),
                  ),
                ),
              ),
              _buildFloatingVoiceBar(palette),
            ],
          ),
        ),
      floatingActionButton: _selectedSegment == 1
          ? null
          : LiquidGlassButton(
              icon: Icons.add_rounded,
              label: 'Keep Memory',
              primaryColor: palette.accentColor,
              onPressed: () {
                if (user != null) {
                  AddMemoryDialog.show(
                    context,
                    spaceId: spaceId,
                    currentUserId: user.id,
                    userNickname: user.nickname,
                    memoriesProvider: memoriesProvider,
                  );
                }
              },
            ),
    );
  }

  Widget _buildOnThisDayBanner(BuildContext context, dynamic palette) {
    final memories = context.select<MemoriesProvider, List<MemoryItem>>((m) => m.memories);
    final now = DateTime.now();
    MemoryItem? match;
    for (final m in memories) {
      final dt = DateTime.tryParse(m.createdAt);
      if (dt == null) continue;
      if (dt.day == now.day &&
          (dt.year < now.year || (dt.year == now.year && dt.month < now.month))) {
        match = m;
        break;
      }
    }
    if (match == null) return const SizedBox.shrink();
    final dt = DateTime.parse(match.createdAt);
    final label = dt.year < now.year
        ? 'On this day · ${now.year - dt.year}y ago'
        : 'On this day · ${now.month - dt.month}m ago';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: palette.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: palette.accentColor.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            Icon(Icons.auto_awesome_rounded, size: 18, color: palette.accentColor),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                      color: palette.accentColor,
                    ),
                  ),
                  Text(
                    match.title.isNotEmpty ? match.title : 'A shared moment',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryText,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: Icon(Icons.close_rounded, size: 16, color: palette.secondaryText),
              onPressed: () => setState(() => _dismissedOnThisDay = true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingVoiceBar(dynamic palette) {
    return AnimatedBuilder(
      animation: VoicePlaybackService.instance,
      builder: (context, _) {
        final svc = VoicePlaybackService.instance;
        if (svc.activeId == null || (!svc.isPlaying && !svc.isPaused)) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: palette.cardBackground,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: palette.accentColor.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: [
                Icon(Icons.graphic_eq_rounded, size: 18, color: palette.accentColor),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    svc.isPlaying ? 'Playing voice whisper...' : 'Voice whisper paused',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryText,
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(
                    svc.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: palette.accentColor,
                  ),
                  onPressed: () => svc.isPlaying ? svc.pause() : svc.resume(),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, size: 18, color: palette.secondaryText),
                  onPressed: () => svc.stop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
