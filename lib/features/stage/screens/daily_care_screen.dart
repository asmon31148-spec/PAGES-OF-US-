import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:confetti/confetti.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/liquid_glass/liquid_glass_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../data/models/daily_care_item.dart';
import '../../../core/services/notification_service.dart';
import '../../../core/services/device_status_service.dart';
import '../../../core/theme/models/theme_palette.dart';

/// Full-Screen Daily Care Schedule & Partner Checkup Screen
class DailyCareScreen extends StatefulWidget {
  const DailyCareScreen({super.key});

  static void show(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const DailyCareScreen(),
      ),
    );
  }

  @override
  State<DailyCareScreen> createState() => _DailyCareScreenState();
}

class _DailyCareScreenState extends State<DailyCareScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  late ConfettiController _confettiController;
  final String _todayKey = DateTime.now().toIso8601String().split('T')[0];
  bool _needsBatteryExemption = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _confettiController = ConfettiController(duration: const Duration(milliseconds: 1500));
    _checkBatteryOptimization();
  }

  Future<void> _checkBatteryOptimization() async {
    final ignoring = await DeviceStatusService.isIgnoringBatteryOptimizations();
    if (mounted) {
      setState(() => _needsBatteryExemption = !ignoring);
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark;
    final auth = context.watch<AuthProvider>();
    final stage = context.watch<StageProvider>();
    final user = auth.user;
    final partner = auth.partner;
    final spaceId = auth.space?.id ?? '';

    final hasPartner = partner != null;
    final partnerName = partner?.nickname ?? 'Partner';
    final userName = user?.nickname ?? 'You';

    // Filter items
    final allItems = stage.dailyCareItems;

    // Items meant for partner (scheduled by user or targeted at partner)
    final forPartnerItems = allItems.where((item) {
      if (!hasPartner) return false;
      return item.targetUserId == partner.id || (item.targetUserId.isEmpty && item.createdById == user?.id);
    }).toList();

    // Items meant for user (scheduled by partner or targeted at user)
    final forMeItems = allItems.where((item) {
      if (!hasPartner) return true; // Solo user sees their items here
      return item.targetUserId == user?.id || (item.targetUserId.isEmpty && item.createdById == partner.id);
    }).toList();

    // Completed counts
    final completedCount = allItems.where((i) => i.isCompletedForDate(_todayKey)).length;
    final totalCount = allItems.length;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LiquidGlassBackground(
        child: SafeArea(
          child: Stack(
          children: [
            Column(
              children: [
                // 1. Top Navigation Bar
                _buildTopBar(context, isDark, spaceId, user?.id, userName, partner?.id, partnerName),

                // 2. Today's Care Summary Card
                _buildSummaryBanner(isDark, completedCount, totalCount, hasPartner, partnerName, forMeItems),

                // 2.5 Battery Optimization Exemption Prompt (when OS restricts alarms)
                if (_needsBatteryExemption)
                  _buildBatteryExemptionBanner(isDark),

                // 3. Segmented Tab Selector
                _buildTabBar(isDark, partnerName, hasPartner),

                // 4. Tab Content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 1: For Partner
                      _buildCareList(
                        items: forPartnerItems,
                        isDark: isDark,
                        spaceId: spaceId,
                        currentUserId: user?.id ?? '',
                        currentUserName: userName,
                        partnerName: partnerName,
                        isManagingForPartner: true,
                        hasPartner: hasPartner,
                      ),

                      // Tab 2: For You (Check off list)
                      _buildCareList(
                        items: forMeItems,
                        isDark: isDark,
                        spaceId: spaceId,
                        currentUserId: user?.id ?? '',
                        currentUserName: userName,
                        partnerName: partnerName,
                        isManagingForPartner: false,
                        hasPartner: hasPartner,
                      ),

                      // Tab 3: Daily Rhythm (All grouped by TimeSlot)
                      _buildTimelineView(
                        items: allItems,
                        isDark: isDark,
                        spaceId: spaceId,
                        currentUserId: user?.id ?? '',
                        currentUserName: userName,
                        partnerName: partnerName,
                        hasPartner: hasPartner,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // Confetti Cannon for when an item is completed
            Align(
              alignment: Alignment.topCenter,
              child: ConfettiWidget(
                confettiController: _confettiController,
                blastDirectionality: BlastDirectionality.explosive,
                shouldLoop: false,
                colors: const [
                  Color(0xFFE57373),
                  Color(0xFF81C784),
                  Color(0xFF64B5F6),
                  Color(0xFFFFD54F),
                  Color(0xFFBA68C8),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.sage,
        foregroundColor: Colors.white,
        elevation: 4,
        onPressed: () => _showAddCareModal(
          context,
          spaceId,
          user?.id ?? '',
          userName,
          partner?.id,
          partnerName,
          hasPartner,
        ),
        icon: const Icon(Icons.add_task_rounded, size: 20),
        label: const Text(
          'Add Care Checkup',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
      ),
    );
  }

  ({Color accent, Color circleBg, Color chipText}) _timeSlotColors(
    String timeSlot,
    bool isDark,
  ) {
    switch (timeSlot.toLowerCase()) {
      case 'morning':
        return (
          accent: isDark ? const Color(0xFFE5AD4E) : const Color(0xFFB5740E),
          circleBg: isDark ? const Color(0xFF362A15) : const Color(0xFFFCF0D4),
          chipText: isDark ? const Color(0xFFF6CB7B) : const Color(0xFF7A4B04),
        );
      case 'afternoon':
        return (
          accent: isDark ? const Color(0xFF63B37C) : const Color(0xFF2E7548),
          circleBg: isDark ? const Color(0xFF172D20) : const Color(0xFFE0F1E5),
          chipText: isDark ? const Color(0xFF8CD6A2) : const Color(0xFF1D5432),
        );
      case 'evening':
      case 'night':
      default:
        return (
          accent: isDark ? const Color(0xFF8196DB) : const Color(0xFF334785),
          circleBg: isDark ? const Color(0xFF1A2138) : const Color(0xFFE2E8F8),
          chipText: isDark ? const Color(0xFFAABAF0) : const Color(0xFF24356B),
        );
    }
  }

  Color _solidCardSurface(ThemePalette palette, bool isDark) {
    final base = isDark ? const Color(0xFF1B1D26) : const Color(0xFFFFFCF7);
    return Color.alphaBlend(
      palette.cardBackground.withValues(alpha: isDark ? 0.55 : 0.65),
      base,
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    bool isDark,
    String spaceId,
    String? currentUserId,
    String currentUserName,
    String? partnerId,
    String partnerName,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: const BoxDecoration(
        color: Colors.transparent,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                color: isDark ? AppColors.darkInk : AppColors.lightInk,
                onPressed: () => Navigator.pop(context),
              ),
              const SizedBox(width: 4),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Daily Care Routine',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: -0.2,
                          color: isDark ? const Color(0xFFF5F3EE) : const Color(0xFF1E1B18),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.rose.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'DAILY SYNC',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: AppColors.rose,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Loving reminders & mutual checkups',
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryBanner(
    bool isDark,
    int completed,
    int total,
    bool hasPartner,
    String partnerName,
    List<DailyCareItem> forMeItems,
  ) {
    final progress = total > 0 ? (completed / total).clamp(0.0, 1.0) : 0.0;
    final percent = (progress * 100).round();
    final pendingForMe = forMeItems.where((i) => !i.isCompletedForDate(_todayKey)).toList();
    final nextReminderText = pendingForMe.isEmpty
        ? (forMeItems.isEmpty ? null : 'All your care checkups done today ✓')
        : 'Next up: ${pendingForMe.first.icon} ${pendingForMe.first.title} • ${pendingForMe.first.scheduledTime}';

    final palette = context.read<ThemeProvider>().currentPalette;
    final progressColor = isDark ? const Color(0xFF56B881) : const Color(0xFF277349);
    final surfaceColor = _solidCardSurface(palette, isDark);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: surfaceColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.11),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.32 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: progressColor.withValues(alpha: isDark ? 0.24 : 0.16),
                      border: Border.all(
                        color: progressColor.withValues(alpha: 0.55),
                        width: 1.2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Text('🌿', style: TextStyle(fontSize: 17)),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mutual Care Progress',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: isDark ? const Color(0xFFF5F3EE) : const Color(0xFF1E1B18),
                        ),
                      ),
                      Text(
                        hasPartner
                            ? '$completed of $total caring checkups done today'
                            : '$completed of $total personal care checkups done',
                        style: TextStyle(
                          fontSize: 11.2,
                          color: isDark ? const Color(0xFFC2BFB8) : const Color(0xFF5A554E),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: progressColor.withValues(alpha: isDark ? 0.24 : 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: progressColor.withValues(alpha: 0.65), width: 1.2),
                ),
                child: Text(
                  '$percent%',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: isDark ? const Color(0xFF7BE0A4) : const Color(0xFF1B5E39),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 10,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : const Color(0xFFE3DDD2),
              valueColor: AlwaysStoppedAnimation<Color>(progressColor),
            ),
          ),
          if (nextReminderText != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFF3EFE6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : Colors.black.withValues(alpha: 0.06),
                ),
              ),
              child: Text(
                nextReminderText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? const Color(0xFFF0EDE7) : const Color(0xFF231F1B),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBatteryExemptionBanner(bool isDark) {
    final palette = context.read<ThemeProvider>().currentPalette;
    final accent = isDark ? const Color(0xFFE5AD4E) : const Color(0xFFB5740E);
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: _solidCardSurface(palette, isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: accent.withValues(alpha: 0.16),
            ),
            child: Icon(Icons.battery_saver_rounded, size: 17, color: accent),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Keep Daily Care Reminders On Time',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: isDark ? const Color(0xFFF5F3EE) : const Color(0xFF1E1B18),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Android battery saver can delay reminders when the app is closed. Allow unrestricted battery so checkups always ring on time.',
                  style: TextStyle(
                    fontSize: 10.5,
                    height: 1.3,
                    color: isDark ? const Color(0xFFC2BFB8) : const Color(0xFF5A554E),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            onPressed: () async {
              await DeviceStatusService.requestIgnoreBatteryOptimizations();
              await Future<void>.delayed(const Duration(milliseconds: 400));
              await _checkBatteryOptimization();
            },
            child: const Text(
              'Allow',
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTabBar(bool isDark, String partnerName, bool hasPartner) {
    final palette = context.read<ThemeProvider>().currentPalette;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _solidCardSurface(palette, isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.black.withValues(alpha: 0.11),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: TabBar(
        controller: _tabController,
        indicator: BoxDecoration(
          color: palette.accentColor,
          borderRadius: BorderRadius.circular(10),
        ),
        indicatorSize: TabBarIndicatorSize.tab,
        dividerColor: Colors.transparent,
        labelColor: palette.onAccentText,
        unselectedLabelColor: palette.secondaryText,
        labelStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
        unselectedLabelStyle: const TextStyle(fontSize: 11.5),
        tabs: [
          Tab(text: hasPartner ? 'For $partnerName' : 'For Partner'),
          const Tab(text: 'For You'),
          const Tab(text: 'Timeline ⏳'),
        ],
      ),
    );
  }

  Widget _buildCareList({
    required List<DailyCareItem> items,
    required bool isDark,
    required String spaceId,
    required String currentUserId,
    required String currentUserName,
    required String partnerName,
    required bool isManagingForPartner,
    required bool hasPartner,
  }) {
    if (!hasPartner && isManagingForPartner) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 60,
                height: 60,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.terra.withValues(alpha: 0.12),
                ),
                alignment: Alignment.center,
                child: const Text('💌', style: TextStyle(fontSize: 26)),
              ),
              const SizedBox(height: 16),
              const Text(
                'Waiting for Partner',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Once your partner pairs their account, you can schedule personalized daily checkups, morning reminders, and gentle nudges for them here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('✨', style: TextStyle(fontSize: 32)),
              const SizedBox(height: 12),
              Text(
                isManagingForPartner
                    ? 'No checkups scheduled for $partnerName yet'
                    : 'No care checkups scheduled for you yet',
                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                isManagingForPartner
                    ? 'Tap the button below to add sweet daily reminders (e.g. hydrate, take vitamins, sleep early) for $partnerName.'
                    : 'Items scheduled by $partnerName or your personal self-care routine will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return _buildCareCard(
          item: item,
          isDark: isDark,
          spaceId: spaceId,
          currentUserId: currentUserId,
          currentUserName: currentUserName,
          partnerName: partnerName,
          isManagingForPartner: isManagingForPartner,
        );
      },
    );
  }

  Widget _buildCareCard({
    required DailyCareItem item,
    required bool isDark,
    required String spaceId,
    required String currentUserId,
    required String currentUserName,
    required String partnerName,
    required bool isManagingForPartner,
  }) {
    final isDone = item.isCompletedForDate(_todayKey);
    final palette = context.read<ThemeProvider>().currentPalette;
    final slot = _timeSlotColors(item.timeSlot, isDark);
    final doneGreen = isDark ? const Color(0xFF47B875) : const Color(0xFF216E42);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: _solidCardSurface(palette, isDark),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDone
              ? doneGreen.withValues(alpha: 0.55)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : Colors.black.withValues(alpha: 0.11)),
          width: 1.1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.07),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 5,
                color: isDone ? doneGreen : slot.accent,
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Top Row: Icon + Title + TimeSlot Pill + Checkbox/Action
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Colored Circle Icon Container
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isDone
                                  ? doneGreen.withValues(alpha: isDark ? 0.24 : 0.16)
                                  : slot.circleBg,
                              border: Border.all(
                                color: (isDone ? doneGreen : slot.accent).withValues(alpha: 0.65),
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(item.icon, style: const TextStyle(fontSize: 21)),
                          ),
                          const SizedBox(width: 12),

                          // Title & Time info
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        item.title,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          decoration: isDone ? TextDecoration.lineThrough : null,
                                          color: isDone
                                              ? (isDark ? const Color(0xFFA0A4AD) : const Color(0xFF6B655D))
                                              : (isDark ? const Color(0xFFF5F3EE) : const Color(0xFF1E1B18)),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 5),
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: slot.circleBg,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: slot.accent.withValues(alpha: 0.35),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.access_time_rounded,
                                            size: 11.5,
                                            color: slot.accent,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            NotificationService.formatWithAmPm(item.scheduledTime),
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: isDark ? const Color(0xFFF5F3EE) : const Color(0xFF1E1B18),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: slot.accent.withValues(alpha: isDark ? 0.25 : 0.16),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              item.scheduledTime.toUpperCase().contains('PM') ? 'PM' : 'AM',
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.w800,
                                                color: slot.chipText,
                                              ),
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '· ${_capitalize(item.timeSlot)}',
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600,
                                              color: slot.chipText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),

                          // Interactive Checkbox / Status
                          if (!isManagingForPartner) ...[
                            // For You: Can check off!
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.mediumImpact();
                                final stage = context.read<StageProvider>();
                                stage.toggleCareItemCompleted(spaceId, item.id, !isDone, currentUserName);
                                if (!isDone) {
                                  _confettiController.play();
                                  ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Completed "${item.title}" for today! 💖'),
                                      duration: const Duration(seconds: 2),
                                      behavior: SnackBarBehavior.floating,
                                    ),
                                  );
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 250),
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: isDone ? doneGreen : Colors.transparent,
                                  border: Border.all(
                                    color: isDone
                                        ? doneGreen
                                        : (isDark ? Colors.white38 : Colors.black38),
                                    width: 2,
                                  ),
                                ),
                                child: isDone
                                    ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
                                    : null,
                              ),
                            ),
                          ] else ...[
                            // For Partner: Clear high-contrast Pending / Done status badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                              decoration: BoxDecoration(
                                color: isDone
                                    ? (isDark ? const Color(0xFF1D4D33) : const Color(0xFF216E42))
                                    : (isDark ? const Color(0xFF3E2C12) : const Color(0xFFF3DEC0)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDone
                                      ? const Color(0xFF3FA066)
                                      : (isDark
                                          ? const Color(0xFFE5AD4E).withValues(alpha: 0.60)
                                          : const Color(0xFFB5740E).withValues(alpha: 0.55)),
                                ),
                              ),
                              child: Text(
                                isDone ? 'Done ✓' : 'Pending',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: isDone
                                      ? Colors.white
                                      : (isDark ? const Color(0xFFF9CF7C) : const Color(0xFF704200)),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),

                      // Caring Note from Partner
                      if (item.caringNote.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF241E1C) : const Color(0xFFF8F3EB),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : Colors.black.withValues(alpha: 0.08),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('“', style: TextStyle(color: slot.accent, fontSize: 16, height: 1.1)),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  item.caringNote,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontStyle: FontStyle.italic,
                                    color: isDark ? const Color(0xFFE6E1D8) : const Color(0xFF2E2924),
                                    height: 1.3,
                                  ),
                                ),
                              ),
                              Text('”', style: TextStyle(color: slot.accent, fontSize: 16, height: 1.1)),
                            ],
                          ),
                        ),
                      ],

                      // Action footer (Care Nudge for partner + Delete for any care item)
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          if (isManagingForPartner)
                            // Gentle Care Nudge Button
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: isDark
                                    ? AppColors.terra.withValues(alpha: 0.22)
                                    : const Color(0xFFF8E5DF),
                                foregroundColor: isDark ? const Color(0xFFF2A48E) : const Color(0xFF9E422B),
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  side: BorderSide(
                                    color: AppColors.terra.withValues(alpha: 0.35),
                                  ),
                                ),
                              ),
                              icon: const Icon(Icons.favorite_rounded, size: 13),
                              label: Text(
                                item.reminderNudgeCount > 0
                                    ? 'Send Nudge (${item.reminderNudgeCount})'
                                    : 'Send Care Nudge 💌',
                                style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold),
                              ),
                              onPressed: () {
                                HapticFeedback.lightImpact();
                                final stage = context.read<StageProvider>();
                                stage.sendCareNudge(
                                  spaceId,
                                  item.id,
                                  currentUserName,
                                  partnerName,
                                  currentUserId: currentUserId,
                                );
                                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Sent gentle care nudge to $partnerName! 💌'),
                                    duration: const Duration(seconds: 2),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                );
                              },
                            )
                          else
                            const SizedBox.shrink(),

                          // Delete / remove option (available for every care item)
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, size: 18),
                            color: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                            tooltip: 'Delete Checkup',
                            onPressed: () => _confirmDelete(context, spaceId, item),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimelineView({
    required List<DailyCareItem> items,
    required bool isDark,
    required String spaceId,
    required String currentUserId,
    required String currentUserName,
    required String partnerName,
    required bool hasPartner,
  }) {
    if (items.isEmpty) {
      return Center(
        child: Text(
          'No care items scheduled',
          style: TextStyle(color: isDark ? AppColors.darkSoft : AppColors.lightSoft),
        ),
      );
    }

    final morningItems = items.where((i) => i.timeSlot == 'morning').toList();
    final afternoonItems = items.where((i) => i.timeSlot == 'afternoon').toList();
    final eveningItems = items.where((i) => i.timeSlot == 'evening').toList();
    final nightItems = items.where((i) => i.timeSlot == 'night').toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
      children: [
        if (morningItems.isNotEmpty)
          _buildTimeSlotSection('🌅 Morning Care', morningItems, isDark, spaceId, currentUserId, currentUserName, partnerName),
        if (afternoonItems.isNotEmpty)
          _buildTimeSlotSection('☀️ Afternoon Care', afternoonItems, isDark, spaceId, currentUserId, currentUserName, partnerName),
        if (eveningItems.isNotEmpty)
          _buildTimeSlotSection('🌆 Evening Wind Down', eveningItems, isDark, spaceId, currentUserId, currentUserName, partnerName),
        if (nightItems.isNotEmpty)
          _buildTimeSlotSection('🌙 Nighttime Rest', nightItems, isDark, spaceId, currentUserId, currentUserName, partnerName),
      ],
    );
  }

  Widget _buildTimeSlotSection(
    String title,
    List<DailyCareItem> slotItems,
    bool isDark,
    String spaceId,
    String currentUserId,
    String currentUserName,
    String partnerName,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, top: 12, bottom: 6),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: _timeSlotColors(
                slotItems.isNotEmpty ? slotItems.first.timeSlot : 'morning',
                isDark,
              ).chipText,
            ),
          ),
        ),
        ...slotItems.map(
          (item) => _buildCareCard(
            item: item,
            isDark: isDark,
            spaceId: spaceId,
            currentUserId: currentUserId,
            currentUserName: currentUserName,
            partnerName: partnerName,
            isManagingForPartner: item.targetUserId != currentUserId && item.createdById == currentUserId,
          ),
        ),
      ],
    );
  }

  void _confirmDelete(BuildContext context, String spaceId, DailyCareItem item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Care Checkup?'),
        content: Text('Remove "${item.title}" from the daily care schedule?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
            onPressed: () async {
              final ok = await context.read<StageProvider>().deleteCareItem(spaceId, item.id);
              if (context.mounted) {
                Navigator.pop(ctx);
                if (!ok) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Only the creator can delete this care item or server unavailable.')),
                  );
                }
              }
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showAddCareModal(
    BuildContext context,
    String spaceId,
    String currentUserId,
    String currentUserName,
    String? partnerId,
    String partnerName,
    bool hasPartner,
  ) {
    final titleController = TextEditingController();
    final noteController = TextEditingController();
    String selectedIcon = '💧';
    String selectedTimeSlot = 'morning';
    String scheduledTime = '08:30 AM';
    String target = hasPartner ? 'partner' : 'me'; // 'partner' or 'me'

    final presets = [
      {'title': 'Drink 500ml Water', 'icon': '💧', 'slot': 'morning', 'time': '08:30 AM'},
      {'title': 'Take Vitamins', 'icon': '💊', 'slot': 'morning', 'time': '09:00 AM'},
      {'title': 'Healthy Lunch', 'icon': '🥗', 'slot': 'afternoon', 'time': '01:00 PM'},
      {'title': 'Mindful Walk', 'icon': '🚶‍♂️', 'slot': 'afternoon', 'time': '04:30 PM'},
      {'title': 'Evening Warm Tea', 'icon': '🍵', 'slot': 'evening', 'time': '08:00 PM'},
      {'title': 'Night Skincare', 'icon': '🧴', 'slot': 'night', 'time': '10:00 PM'},
      {'title': 'Sleep Early', 'icon': '🌙', 'slot': 'night', 'time': '10:30 PM'},
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalCtx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;

            return Container(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
                top: 20,
                left: 20,
                right: 20,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Schedule Care Checkup',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(modalCtx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Quick Inspiration Chips
                    const Text('Quick Suggestions:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: presets.map((p) {
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              avatar: Text(p['icon']!),
                              label: Text(p['title']!, style: const TextStyle(fontSize: 11)),
                              backgroundColor: isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.04),
                              onPressed: () {
                                setModalState(() {
                                  titleController.text = p['title']!;
                                  selectedIcon = p['icon']!;
                                  selectedTimeSlot = p['slot']!;
                                  scheduledTime = p['time']!;
                                });
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Custom Emoji / Icon Picker Row
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: const [
                          '💧', '💊', '🥗', '🚶', '🍵', '🌙', '🧴', '❤️',
                          '📖', '🧘', '✨', '🌸', '🍎', '☀️', '💤', '🫂',
                          '🎧', '💌',
                        ].map((emoji) {
                          final isSelected = selectedIcon == emoji;
                          return GestureDetector(
                            onTap: () => setModalState(() => selectedIcon = emoji),
                            child: Container(
                              width: 38,
                              height: 38,
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.terra.withValues(alpha: 0.22)
                                    : (isDark ? Colors.white10 : Colors.black.withValues(alpha: 0.05)),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isSelected ? AppColors.terra : Colors.transparent,
                                  width: 1.4,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: Text(emoji, style: const TextStyle(fontSize: 18)),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Checkup Title Input
                    TextField(
                      controller: titleController,
                      decoration: InputDecoration(
                        labelText: 'Checkup Title',
                        hintText: 'e.g. Drink warm water, take medicine',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        prefixIcon: Padding(
                          padding: const EdgeInsets.all(10),
                          child: Text(selectedIcon, style: const TextStyle(fontSize: 20)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Time Slot Dropdown
                    DropdownButtonFormField<String>(
                      initialValue: selectedTimeSlot,
                      decoration: InputDecoration(
                        labelText: 'Time Slot Category',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'morning', child: Text('🌅 Morning (5 AM - 12 PM)')),
                        DropdownMenuItem(value: 'afternoon', child: Text('☀️ Afternoon (12 PM - 5 PM)')),
                        DropdownMenuItem(value: 'evening', child: Text('🌆 Evening (5 PM - 9 PM)')),
                        DropdownMenuItem(value: 'night', child: Text('🌙 Night (9 PM - 5 AM)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setModalState(() => selectedTimeSlot = val);
                      },
                    ),
                    const SizedBox(height: 12),

                    // Scheduled Exact Time & AM/PM Dual Selector
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Exact Notification Time & AM/PM',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            // 1. Clock Picker Card (Tap to pick hour:min on clock)
                            Expanded(
                              child: GestureDetector(
                                onTap: () async {
                                  HapticFeedback.selectionClick();
                                  final tod = NotificationService.parseTimeString(scheduledTime) ??
                                      const TimeOfDay(hour: 8, minute: 30);
                                  final picked = await showTimePicker(
                                    context: ctx,
                                    initialTime: tod,
                                    builder: (context, child) {
                                      return Theme(
                                        data: isDark ? ThemeData.dark() : ThemeData.light(),
                                        child: child!,
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    setModalState(() {
                                      final hour = picked.hourOfPeriod == 0 ? 12 : picked.hourOfPeriod;
                                      final minute = picked.minute.toString().padLeft(2, '0');
                                      final period = picked.period == DayPeriod.am ? 'AM' : 'PM';
                                      scheduledTime = '${hour.toString().padLeft(2, '0')}:$minute $period';
                                      if (picked.hour >= 5 && picked.hour < 12) {
                                        selectedTimeSlot = 'morning';
                                      } else if (picked.hour >= 12 && picked.hour < 17) {
                                        selectedTimeSlot = 'afternoon';
                                      } else if (picked.hour >= 17 && picked.hour < 21) {
                                        selectedTimeSlot = 'evening';
                                      } else {
                                        selectedTimeSlot = 'night';
                                      }
                                    });
                                  }
                                },
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                  decoration: BoxDecoration(
                                    color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.04),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isDark ? Colors.white.withValues(alpha: 0.15) : Colors.black.withValues(alpha: 0.12),
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.access_time_filled_rounded, size: 18, color: AppColors.sage),
                                      const SizedBox(width: 8),
                                      Text(
                                        NotificationService.formatWithAmPm(scheduledTime),
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: 0.2,
                                          color: isDark ? AppColors.darkInk : AppColors.lightInk,
                                        ),
                                      ),
                                      const Spacer(),
                                      const Icon(Icons.touch_app_rounded, size: 14, color: AppColors.slate),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),

                            // 2. Clear AM / PM Quick Switcher Chips
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    final tod = NotificationService.parseTimeString(scheduledTime) ??
                                        const TimeOfDay(hour: 8, minute: 30);
                                    final hour12 = tod.hourOfPeriod == 0 ? 12 : tod.hourOfPeriod;
                                    final minute = tod.minute.toString().padLeft(2, '0');
                                    setModalState(() {
                                      scheduledTime = '${hour12.toString().padLeft(2, '0')}:$minute AM';
                                      selectedTimeSlot = (hour12 >= 5 && hour12 < 12) ? 'morning' : 'night';
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: scheduledTime.toUpperCase().contains('AM')
                                          ? AppColors.gold.withValues(alpha: 0.25)
                                          : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.03)),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: scheduledTime.toUpperCase().contains('AM')
                                            ? AppColors.gold
                                            : Colors.transparent,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Text(
                                      '☀️ AM',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: scheduledTime.toUpperCase().contains('AM')
                                            ? (isDark ? Colors.amberAccent : Colors.orange[900])
                                            : (isDark ? AppColors.darkSoft : AppColors.lightSoft),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                GestureDetector(
                                  onTap: () {
                                    HapticFeedback.lightImpact();
                                    final tod = NotificationService.parseTimeString(scheduledTime) ??
                                        const TimeOfDay(hour: 8, minute: 30);
                                    final hour12 = tod.hourOfPeriod == 0 ? 12 : tod.hourOfPeriod;
                                    final minute = tod.minute.toString().padLeft(2, '0');
                                    setModalState(() {
                                      scheduledTime = '${hour12.toString().padLeft(2, '0')}:$minute PM';
                                      selectedTimeSlot = (hour12 < 5 || hour12 == 12) ? 'afternoon' : (hour12 < 9 ? 'evening' : 'night');
                                    });
                                  },
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    decoration: BoxDecoration(
                                      color: scheduledTime.toUpperCase().contains('PM')
                                          ? Colors.purple.withValues(alpha: 0.25)
                                          : (isDark ? Colors.white.withValues(alpha: 0.06) : Colors.black.withValues(alpha: 0.03)),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: scheduledTime.toUpperCase().contains('PM')
                                            ? Colors.purpleAccent
                                            : Colors.transparent,
                                        width: 1.2,
                                      ),
                                    ),
                                    child: Text(
                                      '🌙 PM',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.bold,
                                        color: scheduledTime.toUpperCase().contains('PM')
                                            ? (isDark ? Colors.purpleAccent : Colors.purple[800])
                                            : (isDark ? AppColors.darkSoft : AppColors.lightSoft),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Caring Note for Partner
                    TextField(
                      controller: noteController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'Sweet Caring Note (Optional)',
                        hintText: 'e.g. Stay hydrated and don’t overwork today! 💕',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Who is this for?
                    if (hasPartner) ...[
                      const Text('Schedule for:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          ChoiceChip(
                            label: Text('For $partnerName 💖'),
                            selected: target == 'partner',
                            onSelected: (_) => setModalState(() => target = 'partner'),
                          ),
                          const SizedBox(width: 8),
                          ChoiceChip(
                            label: const Text('For Me 🤍'),
                            selected: target == 'me',
                            onSelected: (_) => setModalState(() => target = 'me'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],

                    // Save Button
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.sage,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        onPressed: () {
                          final title = titleController.text.trim();
                          if (title.isEmpty) return;

                          final targetUserId = target == 'partner' ? (partnerId ?? '') : currentUserId;
                          final targetUserName = target == 'partner' ? partnerName : currentUserName;

                          final newItem = DailyCareItem(
                            id: 'care_${DateTime.now().millisecondsSinceEpoch}',
                            title: title,
                            icon: selectedIcon,
                            scheduledTime: scheduledTime,
                            timeSlot: selectedTimeSlot,
                            caringNote: noteController.text.trim(),
                            targetUserId: targetUserId,
                            targetUserName: targetUserName,
                            createdById: currentUserId,
                            createdByName: currentUserName,
                          );

                          context.read<StageProvider>().addCareItem(
                            spaceId,
                            newItem,
                            currentUserId: currentUserId,
                            partnerName: partnerName,
                          );
                          Navigator.pop(modalCtx);
                          HapticFeedback.lightImpact();

                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Scheduled care checkup: "$title" ✨'),
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        },
                        child: const Text(
                          'Save Care Checkup',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static String _capitalize(String str) {
    if (str.isEmpty) return '';
    return str[0].toUpperCase() + str.substring(1);
  }
}
