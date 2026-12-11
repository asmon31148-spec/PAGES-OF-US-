import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../providers/theme_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/stage_provider.dart';
import '../../../providers/world_provider.dart';
import '../../../widgets/editorial_ui.dart';

class StagePresenceView extends StatelessWidget {
  final VoidCallback onOpenMoodModal;
  final VoidCallback onOpenPairModal;
  final VoidCallback onOpenProfileModal;

  const StagePresenceView({
    super.key,
    required this.onOpenMoodModal,
    required this.onOpenPairModal,
    required this.onOpenProfileModal,
  });

  void _sendHello(
    BuildContext context,
    AuthProvider authProvider,
    StageProvider stageProvider,
    bool isDark,
  ) {
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    if (space != null && user != null) {
      HapticFeedback.lightImpact();
      stageProvider.sendPulse(space.id, user.id, user.nickname);

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                size: 15,
                color: AppColors.terra,
              ),
              const SizedBox(width: 8),
              Text(
                partner != null
                    ? 'A little hello sent to ${partner.nickname} ✨'
                    : 'Connect your partner to send a live hello ✨',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkInk : AppColors.lightInk,
                ),
              ),
            ],
          ),
          backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          duration: const Duration(milliseconds: 1400),
          behavior: SnackBarBehavior.floating,
          elevation: 6,
          margin: const EdgeInsets.only(bottom: 24, left: 40, right: 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: AppColors.terra.withOpacity(0.35),
              width: 1,
            ),
          ),
        ),
      );
    }
  }

  void _sendHeartbeat(
    BuildContext context,
    AuthProvider authProvider,
    StageProvider stageProvider,
    bool isDark,
  ) {
    final user = authProvider.user;
    final partner = authProvider.partner;
    final space = authProvider.space;

    if (space != null && user != null) {
      stageProvider.sendHeartbeatPulse(space.id, user.id, user.nickname);

      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.favorite_rounded,
                size: 16,
                color: Color(0xFFE07A5F),
              ),
              const SizedBox(width: 8),
              Text(
                partner != null
                    ? 'Thinking of you pulse sent to ${partner.nickname} ♥'
                    : 'A gentle heartbeat pulse sent ♥',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: isDark ? AppColors.darkInk : AppColors.lightInk,
                ),
              ),
            ],
          ),
          backgroundColor: isDark ? AppColors.darkCard : AppColors.lightCard,
          duration: const Duration(milliseconds: 1600),
          behavior: SnackBarBehavior.floating,
          elevation: 6,
          margin: const EdgeInsets.only(bottom: 24, left: 40, right: 40),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(
              color: const Color(0xFFE07A5F).withOpacity(0.5),
              width: 1,
            ),
          ),
        ),
      );
    }
  }

  static void showGentleModeSheet(BuildContext context) {
    final authProvider = context.read<AuthProvider>();
    final stageProvider = context.read<StageProvider>();
    final isDark = context.read<ThemeProvider>().isDark;
    final user = authProvider.user;
    final space = authProvider.space;
    if (user == null || space == null) return;

    final isGentle = stageProvider.isGentleMode;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF16181F).withValues(alpha: 0.96)
                    : Colors.white.withValues(alpha: 0.96),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border.all(
                  color: isDark ? Colors.white12 : Colors.black12,
                  width: 1.0,
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isGentle ? const Color(0xFF6366F1) : const Color(0xFFE07A5F),
                    ),
                    child: Center(
                      child: Icon(
                        isGentle ? Icons.nightlight_round : Icons.wb_sunny_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isGentle ? 'Resting in Quiet Shell 🌙' : 'Quiet Shell Sanctuary',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isGentle
                        ? 'Your quiet shell is currently active. Push vibrations and alert sounds are muted, and your partner sees that you love them and are resting peacefully.'
                        : 'When life feels loud, heavy, or emotionally overwhelming, step into your quiet shell. It mutes alert vibrations, softens the app, and lets your partner know you love them and are simply taking time to recharge.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.45,
                      color: isDark ? AppColors.darkSoft : AppColors.lightSoft,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      stageProvider.toggleGentleMode(space.id, user.id);
                      HapticFeedback.mediumImpact();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isGentle ? const Color(0xFF6366F1) : const Color(0xFFE07A5F),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      elevation: 4,
                    ),
                    child: Text(
                      isGentle ? 'Exit Quiet Shell ✨' : 'Enter Quiet Shell 🌙',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDark;
    final authProvider = context.watch<AuthProvider>();
    final stageProvider = context.watch<StageProvider>();
    final worldProvider = context.watch<WorldProvider>();

    final user = authProvider.user;
    final partner = authProvider.partner;
    final isPaired = authProvider.isPaired;
    final myMood = stageProvider.myMood;
    final partnerMood = stageProvider.partnerMood;
    final isPulsing = stageProvider.isPulsing;

    // Atmospheric living glow reflecting partner's sky
    final partnerWeather = worldProvider.partnerWeather;
    Color skyGlow = Colors.transparent;
    if (partnerWeather != null) {
      if ((partnerWeather.weatherCode >= 51 && partnerWeather.weatherCode <= 67) ||
          (partnerWeather.weatherCode >= 80 && partnerWeather.weatherCode <= 82)) {
        skyGlow = const Color(0xFF38BDF8); // Soft rain blue
      } else if (!partnerWeather.isDay) {
        skyGlow = const Color(0xFF818CF8); // Soft starlight indigo
      } else {
        skyGlow = const Color(0xFFFBBF24); // Warm daylight gold
      }
    }

    final palette = context.watch<ThemeProvider>().currentPalette;
    final isHelloSent = isPulsing;

    return EditorialCard(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      radius: 24,
      showFolderTabs: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'LIVE PRESENCE',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.7,
                  color: palette.accentColor,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3.5),
                decoration: ShapeDecoration(
                  color: palette.resolvedBadgeBg(isDark),
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  isHelloSent
                      ? 'Hello sent ✓'
                      : (isPaired ? 'Connected' : 'Solo'),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: palette.resolvedBadgeText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Send a little hello',
            style: TextStyle(
              fontFamily: 'serif',
              fontSize: 21,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.3,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            isHelloSent
                ? 'A little hello is on its way.'
                : 'Tap to say hello · Hold center orb for a heartbeat',
            style: TextStyle(
              fontSize: 12,
              color: palette.secondaryText,
            ),
          ),
          const SizedBox(height: 16),
          Stack(
            alignment: Alignment.center,
            children: [
          // Curved Dotted Tether Line connecting User and Partner through Center Orb
          if (isPaired && partner != null)
            Positioned(
              left: 48,
              right: 48,
              top: 16,
              height: 44,
              child: CustomPaint(
                painter: _CurvedTetherPainter(
                  color: isPulsing
                      ? palette.accentColor
                      : palette.secondaryText.withValues(alpha: isDark ? 0.45 : 0.40),
                  strokeWidth: isPulsing ? 2.2 : 1.5,
                ),
              ),
            ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // 1. User Avatar + Aura + Thought
              SizedBox(
                width: 96,
                child: GestureDetector(
                  onTap: onOpenMoodModal,
                  child: Column(
                  children: [
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Mood Aura Ring (Crisp, clean, high-definition border ring)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 300),
                          width: 66,
                          height: 66,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: (myMood?.glowColor ?? AppColors.sageLight).withValues(alpha: 0.85),
                              width: 2.0,
                            ),
                          ),
                        ),
                        // Avatar Image or Initial
                        CircleAvatar(
                          radius: 30,
                          backgroundColor:
                              isDark ? AppColors.darkCard : AppColors.lightCard,
                          backgroundImage: user?.avatarUrl != null
                              ? CachedNetworkImageProvider(user!.avatarUrl!)
                              : null,
                          child: user?.avatarUrl == null
                              ? Text(
                                  user?.nickname.isNotEmpty == true
                                      ? user!.nickname.substring(0, 1).toUpperCase()
                                      : 'Y',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? AppColors.darkInk
                                        : AppColors.lightInk,
                                  ),
                                )
                              : null,
                        ),
                        // Mood Badge
                        if (myMood != null)
                          Positioned(
                            bottom: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? AppColors.darkSurface
                                    : AppColors.lightSurface,
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                myMood.emoji,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          ),
                        if (stageProvider.isGentleMode)
                          Positioned(
                            top: 0,
                            right: 0,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: const BoxDecoration(
                                color: Color(0xFF6366F1),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(Icons.nightlight_round, size: 10, color: Colors.white),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      user?.nickname ?? 'You',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: isDark ? AppColors.darkInk : AppColors.lightInk,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => showGentleModeSheet(context),
                      behavior: HitTestBehavior.opaque,
                      child: Text(
                        stageProvider.isGentleMode
                            ? '🌙 Quiet shell active'
                            : (user?.thought ?? (myMood?.label ?? 'Set mood aura ✨')),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 10,
                          color: stageProvider.isGentleMode
                              ? const Color(0xFF818CF8)
                              : (isDark ? AppColors.darkSoft : AppColors.lightSoft),
                          fontWeight: stageProvider.isGentleMode ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ),

              // 2. Central Live Celestial Pulse Beacon (Tap for Hello, Long Press for Heartbeat)
              ValueListenableBuilder<bool>(
                valueListenable: stageProvider.isHeartbeatActiveNotifier,
                builder: (context, isHeartbeat, _) {
                  return StagePulseBeacon(
                    isPulsing: isPulsing,
                    isHeartbeatActive: isHeartbeat,
                    isDark: isDark,
                    onTap: () => _sendHello(
                      context,
                      authProvider,
                      stageProvider,
                      isDark,
                    ),
                    onLongPress: () => _sendHeartbeat(
                      context,
                      authProvider,
                      stageProvider,
                      isDark,
                    ),
                  );
                },
              ),

              // 3. Partner Avatar or Connect Button (Tap for Hello, Long-press for Heartbeat)
              SizedBox(
                width: 96,
                child: isPaired && partner != null
                    ? GestureDetector(
                        onTap: () => _sendHello(
                        context,
                        authProvider,
                        stageProvider,
                        isDark,
                      ),
                      onLongPress: () => _sendHeartbeat(
                        context,
                        authProvider,
                        stageProvider,
                        isDark,
                      ),
                      behavior: HitTestBehavior.opaque,
                      child: Column(
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              // Mood Aura Ring (Crisp, clean, high-definition border ring)
                            AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              width: 66,
                              height: 66,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: (partnerMood?.glowColor ?? AppColors.rose).withValues(alpha: 0.85),
                                  width: 2.0,
                                ),
                              ),
                            ),
                            CircleAvatar(
                              radius: 30,
                              backgroundColor: isDark
                                  ? AppColors.darkCard
                                  : AppColors.lightCard,
                              backgroundImage: partner.avatarUrl != null
                                  ? CachedNetworkImageProvider(partner.avatarUrl!)
                                  : null,
                              child: partner.avatarUrl == null
                                  ? Text(
                                      partner.nickname.isNotEmpty
                                          ? partner.nickname
                                              .substring(0, 1)
                                              .toUpperCase()
                                          : 'P',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: isDark
                                            ? AppColors.darkInk
                                            : AppColors.lightInk,
                                      ),
                                    )
                                  : null,
                            ),
                            if (partnerMood != null)
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lightSurface,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    partnerMood.emoji,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ),
                            if (stageProvider.partnerGentleMode)
                              Positioned(
                                top: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF6366F1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.nightlight_round, size: 10, color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          partner.nickname,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color:
                                isDark ? AppColors.darkInk : AppColors.lightInk,
                          ),
                        ),
                        ValueListenableBuilder<bool>(
                          valueListenable: stageProvider.isHeartbeatActiveNotifier,
                          builder: (context, isHeartbeat, _) {
                            if (isHeartbeat) {
                              return const Text(
                                '♥ Feeling heartbeat...',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFE07A5F),
                                ),
                              );
                            }
                            if (stageProvider.partnerGentleMode) {
                              return const Text(
                                '🌙 Resting in quiet shell (loves you)',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF818CF8),
                                ),
                              );
                            }
                            return Text(
                              partner.thought ?? (partnerMood?.label ?? 'Together'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark
                                    ? AppColors.darkSoft
                                    : AppColors.lightSoft,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  )
                  : GestureDetector(
                      onTap: onOpenPairModal,
                      child: Column(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.sageLight.withOpacity(0.12),
                              border: Border.all(
                                color: AppColors.sageLight,
                                style: BorderStyle.solid,
                                width: 1.5,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: const Icon(
                              Icons.add,
                              color: AppColors.sageLight,
                              size: 24,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Connect partner',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: AppColors.sageLight,
                            ),
                          ),
                          Text(
                            'Tap to pair ＋',
                            style: TextStyle(
                              fontSize: 10,
                              color: isDark
                                  ? AppColors.darkSoft
                                  : AppColors.lightSoft,
                            ),
                          ),
                        ],
                      ),
                    ),
              ),
              ],
            ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: EditorialPillButton(
                  label: isHelloSent ? 'Hello sent ✓' : 'Send hello',
                  icon: isHelloSent
                      ? Icons.check_rounded
                      : Icons.favorite_outline_rounded,
                  onTap: () =>
                      _sendHello(context, authProvider, stageProvider, isDark),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: EditorialPillButton(
                  label: 'Set mood aura',
                  icon: Icons.auto_awesome_outlined,
                  outlined: true,
                  onTap: onOpenMoodModal,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Dynamic Central Celestial Pulse Beacon Widget
/// Features expanding concentric fluid wave ripples, tactile bloom physics,
/// and a luminous starlight sign instead of generic emojis.
class StagePulseBeacon extends StatefulWidget {
  final bool isPulsing;
  final bool isHeartbeatActive;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const StagePulseBeacon({
    super.key,
    required this.isPulsing,
    this.isHeartbeatActive = false,
    required this.isDark,
    required this.onTap,
    this.onLongPress,
  });

  @override
  State<StagePulseBeacon> createState() => _StagePulseBeaconState();
}

class _StagePulseBeaconState extends State<StagePulseBeacon>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.90)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 15,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.90, end: 1.22)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 35,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.22, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 50,
      ),
    ]).animate(_animController);

    _rotationAnimation = Tween<double>(begin: 0.0, end: 0.125).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeOutCubic),
      ),
    );

    if (widget.isPulsing || widget.isHeartbeatActive) {
      _animController.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant StagePulseBeacon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.isPulsing && !oldWidget.isPulsing) ||
        (widget.isHeartbeatActive && !oldWidget.isHeartbeatActive)) {
      _animController.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  void _handleTap() {
    _animController.forward(from: 0.0);
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;

    return GestureDetector(
      onTap: _handleTap,
      onLongPress: widget.onLongPress,
      behavior: HitTestBehavior.opaque,
      child: AnimatedBuilder(
        animation: _animController,
        builder: (context, child) {
          final progress = _animController.value;
          final isPulsing = widget.isPulsing || widget.isHeartbeatActive || _animController.isAnimating;

          return SizedBox(
            width: 72,
            height: 72,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // 1. Fluid Concentric Expanding Ripple Waves
                if (progress > 0.0 && progress < 1.0)
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _PulseRipplePainter(
                        progress: progress,
                        color: widget.isHeartbeatActive ? const Color(0xFFE07A5F) : AppColors.terra,
                      ),
                    ),
                  ),

                // 2. Ambient Starlight Energy Halo
                if (isPulsing)
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: (widget.isHeartbeatActive ? const Color(0xFFE07A5F) : AppColors.terra)
                            .withValues(alpha: (0.65 * (1.0 - (progress * 0.5))).clamp(0.0, 1.0)),
                        width: 1.5,
                      ),
                    ),
                  ),

                // 2b. Theme-crafted concentric dashed / stitched halo around orb
                if (!isPulsing)
                  Builder(
                    builder: (ctx) {
                      final pal = ctx.watch<ThemeProvider>().currentPalette;
                      if (pal.surfaceStyle == ThemeSurfaceStyle.kawaiiBlush) {
                        return CustomPaint(
                          size: const Size(68, 68),
                          painter: StitchedBorderPainter(
                            color: pal.accentColor.withValues(alpha: 0.55),
                            radius: 34,
                            inset: 1.5,
                            dashLength: 4.0,
                            dashGap: 3.0,
                            strokeWidth: 1.2,
                          ),
                        );
                      }
                      if (pal.surfaceStyle == ThemeSurfaceStyle.stitchedLinen) {
                        return CustomPaint(
                          size: const Size(62, 62),
                          painter: StitchedBorderPainter(
                            color: pal.crispBorderColor(isDark).withValues(alpha: 0.72),
                            radius: 31,
                            inset: 1.5,
                            dashLength: 4.0,
                            dashGap: 3.0,
                            strokeWidth: 1.1,
                          ),
                        );
                      }
                      return const SizedBox.shrink();
                    },
                  ),

                // 3. Central Tactile Beacon Button
                Transform.scale(
                  scale: _scaleAnimation.value,
                  child: RotationTransition(
                    turns: _rotationAnimation,
                    child: Builder(
                      builder: (ctx) {
                        final pal = ctx.watch<ThemeProvider>().currentPalette;
                        final accent = pal.accentColor;
                        return Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isPulsing
                                ? accent.withValues(alpha: 0.22)
                                : pal.flatSurfaceColor(isDark),
                            border: Border.all(
                              color: isPulsing ? accent : pal.crispBorderColor(isDark),
                              width: isPulsing ? 1.5 : 1.0,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: (pal.surfaceStyle == ThemeSurfaceStyle.kawaiiBlush
                                        ? accent
                                        : Colors.black)
                                    .withValues(alpha: isDark ? 0.35 : 0.10),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: widget.isHeartbeatActive
                              ? Icon(Icons.favorite_rounded, size: 24, color: accent)
                              : (isPulsing
                                  ? Icon(Icons.auto_awesome_rounded, size: 24, color: accent)
                                  : Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 19,
                                      color: pal.secondaryText,
                                    )),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// CustomPainter that renders organic expanding water-ripple wavefronts
class _PulseRipplePainter extends CustomPainter {
  final double progress;
  final Color color;

  _PulseRipplePainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;

    final center = Offset(size.width / 2, size.height / 2);
    // Expand from inner button radius (26px) up to 68px (136px diameter)
    const minRadius = 26.0;
    const maxRadius = 68.0;

    for (int i = 0; i < 3; i++) {
      final waveDelay = i * 0.16;
      if (progress < waveDelay) continue;

      final waveProgress = (progress - waveDelay) / (1.0 - waveDelay);
      final curved = Curves.easeOutCubic.transform(waveProgress);
      final radius = minRadius + curved * (maxRadius - minRadius);
      final opacity = ((1.0 - curved) * 0.65).clamp(0.0, 1.0);

      final strokePaint = Paint()
        ..color = color.withOpacity(opacity * (1.0 - (i * 0.2)))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 + (1.0 - curved) * 1.5;

      canvas.drawCircle(center, radius, strokePaint);

      // Delicate soft glow on the primary leading wave
      if (i == 0 && curved < 0.5) {
        final glowPaint = Paint()
          ..color =
              color.withOpacity((0.14 * (1.0 - curved * 2)).clamp(0.0, 1.0))
          ..style = PaintingStyle.fill;
        canvas.drawCircle(center, radius, glowPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _PulseRipplePainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}

/// Draws a graceful curved dashed arc from Left Avatar -> Center Orb -> Right Avatar.
class _CurvedTetherPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;

  const _CurvedTetherPainter({
    required this.color,
    this.strokeWidth = 1.5,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    final midX = size.width * 0.5;
    final yEdge = size.height * 0.36;
    final yPeak = size.height * 0.72;

    final leftArc = Path()
      ..moveTo(0, yEdge)
      ..quadraticBezierTo(size.width * 0.25, yPeak, midX, yEdge);
    final rightArc = Path()
      ..moveTo(midX, yEdge)
      ..quadraticBezierTo(size.width * 0.75, yPeak, size.width, yEdge);

    for (final path in [leftArc, rightArc]) {
      for (final metric in path.computeMetrics()) {
        double dist = 0.0;
        while (dist < metric.length) {
          final next = (dist + 4.5).clamp(0.0, metric.length);
          canvas.drawPath(metric.extractPath(dist, next), paint);
          dist += 8.5;
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CurvedTetherPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}
