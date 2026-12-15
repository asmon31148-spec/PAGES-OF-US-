import 'dart:async';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:games_core/games_core.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../../music/screens/music_sanctuary_screen.dart';
import '../../stage/widgets/profile_modal.dart';
import '../services/playroom_rtdb_service.dart';
import '../solo/solo_mode_sheet.dart';
import '../solo/solo_stats_service.dart';
import 'heist_screen.dart';
import 'mind_meld_screen.dart';
import 'territory_grid_screen.dart';

class PlayroomHubScreen extends StatefulWidget {
  const PlayroomHubScreen({super.key});

  @override
  State<PlayroomHubScreen> createState() => _PlayroomHubScreenState();
}

class _PlayroomHubScreenState extends State<PlayroomHubScreen> {
  final _rtdb = PlayroomRtdbService.instance;
  bool _weeklyLeaderboard = true;
  Timer? _presenceTicker;
  final ValueNotifier<int> _clockTick = ValueNotifier<int>(0);
  String? _myUid;
  String? _partnerUid;
  String? _boundPartnerUid;
  Stream<PlayroomPresence>? _partnerPresStream;
  Stream<Map<String, dynamic>>? _lobbiesStream;
  Stream<Map<String, dynamic>>? _statsStream;
  final Map<String, String> _soloBestBadges = {};

  Future<void> _refreshSoloBadges() async {
    await SoloStatsService.ensureLoaded();
    const games = ['territory_grid', 'heist', 'mind_meld'];
    final next = <String, String>{};
    for (final g in games) {
      for (final d in [BotDifficulty.hard, BotDifficulty.medium, BotDifficulty.easy]) {
        final rec = await SoloStatsService.getRecord(g, d);
        if (rec.wins > 0) {
          final label = switch (d) {
            BotDifficulty.hard => 'Hard ✓',
            BotDifficulty.medium => 'Med ✓',
            BotDifficulty.easy => 'Easy ✓',
          };
          next[g] = label;
          break;
        }
      }
    }
    if (mounted) {
      setState(() {
        _soloBestBadges
          ..clear()
          ..addAll(next);
      });
    }
  }

  void _ensureStreams(String partnerUid) {
    if (_lobbiesStream == null) {
      _lobbiesStream = _rtdb.streamAllLobbies().asBroadcastStream();
      _statsStream = _rtdb.streamStats().asBroadcastStream();
    }
    if (_boundPartnerUid != partnerUid || _partnerPresStream == null) {
      _boundPartnerUid = partnerUid;
      _partnerPresStream = _rtdb.streamPresence(partnerUid).asBroadcastStream();
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(SoloStatsService.ensureLoaded());
    unawaited(_refreshSoloBadges());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      _myUid = auth.user?.id;
      _partnerUid = auth.partner?.id;
      if (_myUid != null && _myUid!.isNotEmpty) {
        _rtdb.enterPlayroomPresence(_myUid!);
        unawaited(_rtdb.runHousekeeping());
      }
    });
    _presenceTicker = Timer.periodic(const Duration(seconds: 5), (_) {
      if (mounted) _clockTick.value++;
    });
  }

  @override
  void dispose() {
    _presenceTicker?.cancel();
    _clockTick.dispose();
    _rtdb.leavePlayroomPresence();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;
    final auth = context.watch<AuthProvider>();

    final myUser = auth.user;
    final partner = auth.partner;
    final myUid = myUser?.id ?? '';
    final partnerUid = partner?.id ?? '';
    final myName = myUser?.nickname.isNotEmpty == true ? myUser!.nickname : 'You';
    final partnerName =
        partner?.nickname.isNotEmpty == true ? partner!.nickname : 'Partner';
    final spaceId = auth.space?.id ?? '';
    _ensureStreams(partnerUid);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              // 1. App Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.flatSurfaceColor(isDark),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Our Playroom',
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 21,
                          fontWeight: FontWeight.bold,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.tune_rounded, color: palette.primaryText, size: 21),
                      tooltip: 'Playroom Graphics & Motion',
                      onPressed: () => _showGraphicsSettingsSheet(palette, isDark),
                    ),
                    IconButton(
                      icon: Icon(Icons.headphones_outlined, color: palette.primaryText),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const MusicSanctuaryScreen()),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => ProfileModal.show(context),
                      child: _AvatarBadge(
                        avatarUrl: myUser?.avatarUrl,
                        name: myName,
                        size: 34,
                        palette: palette,
                        isDark: isDark,
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: StreamBuilder<PlayroomPresence>(
                  stream: _partnerPresStream,
                  builder: (context, partnerPresSnap) {
                    final partnerPres = partnerPresSnap.data ??
                        PlayroomPresence(
                          uid: partnerUid,
                          online: false,
                          screen: 'offline',
                          heartbeatAtMs: 0,
                        );
                    final serverNow = _rtdb.serverNowMs;
                    final partnerLive = partnerPres.isLiveInPlayroom(serverNow);

                    return StreamBuilder<Map<String, dynamic>>(
                      stream: _lobbiesStream,
                      builder: (context, lobbiesSnap) {
                        final lobbies = lobbiesSnap.data ?? const {};
                        return StreamBuilder<Map<String, dynamic>>(
                          stream: _statsStream,
                          builder: (context, statsSnap) {
                            final statsLoading = !statsSnap.hasData &&
                                !statsSnap.hasError &&
                                statsSnap.connectionState == ConnectionState.waiting;
                            final stats = statsSnap.data ?? const {};

                            return ListView(
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                              children: [
                                // 2. Presence Strip (updates independently via _clockTick)
                                ValueListenableBuilder<int>(
                                  valueListenable: _clockTick,
                                  builder: (_, __, ___) {
                                    final now = _rtdb.serverNowMs;
                                    return _buildPresenceStrip(
                                      palette: palette,
                                      isDark: isDark,
                                      myName: myName,
                                      myAvatar: myUser?.avatarUrl,
                                      partnerName: partnerName,
                                      partnerAvatar: partner?.avatarUrl,
                                      partnerPresence: partnerPres,
                                      serverNow: now,
                                    );
                                  },
                                ),
                                const SizedBox(height: 16),

                                // 3. 2x2 Game Tiles
                                if (statsLoading)
                                  _buildSkeletonGrid(palette, isDark)
                                else
                                  _buildGamesGrid(
                                    context: context,
                                    palette: palette,
                                    isDark: isDark,
                                    myUid: myUid,
                                    myName: myName,
                                    partnerUid: partnerUid,
                                    partnerName: partnerName,
                                    spaceId: spaceId,
                                    partnerLive: partnerLive,
                                    lobbies: lobbies,
                                    stats: stats,
                                  ),
                                const SizedBox(height: 16),

                                // 4. Overall Leaderboard Card
                                _buildLeaderboardCard(
                                  palette: palette,
                                  isDark: isDark,
                                  myUid: myUid,
                                  myName: myName,
                                  myAvatar: myUser?.avatarUrl,
                                  partnerUid: partnerUid,
                                  partnerName: partnerName,
                                  partnerAvatar: partner?.avatarUrl,
                                  stats: stats,
                                ),
                                const SizedBox(height: 14),

                                // 5. How to play link row
                                _buildHowToPlayRow(
                                  context: context,
                                  palette: palette,
                                  isDark: isDark,
                                  myUid: myUid,
                                  myName: myName,
                                  partnerUid: partnerUid,
                                  partnerName: partnerName,
                                ),
                              ],
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPresenceStrip({
    required ThemePalette palette,
    required bool isDark,
    required String myName,
    required String? myAvatar,
    required String partnerName,
    required String? partnerAvatar,
    required PlayroomPresence partnerPresence,
    required int serverNow,
  }) {
    final partnerLive = partnerPresence.isLiveInPlayroom(serverNow);
    final partnerElsewhere = partnerPresence.isOnlineElsewhere(serverNow);
    final partnerStatus = partnerLive
        ? 'Online, in the playroom'
        : partnerElsewhere
            ? 'Online, elsewhere in the app'
            : _formatLastSeen(partnerPresence.heartbeatAtMs, serverNow);

    return EditorialCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      radius: 20,
      child: Row(
        children: [
          Expanded(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _AvatarBadge(
                      avatarUrl: myAvatar,
                      name: myName,
                      size: 46,
                      palette: palette,
                      isDark: isDark,
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: const Color(0xFF22C55E),
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.cardBackground, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  myName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Online, in the playroom',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: palette.secondaryText),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Column(
              children: [
                Icon(Icons.auto_awesome, color: palette.accentColor, size: 20),
                const SizedBox(height: 2),
                Text(
                  'vs',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: palette.secondaryText,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _AvatarBadge(
                      avatarUrl: partnerAvatar,
                      name: partnerName,
                      size: 46,
                      palette: palette,
                      isDark: isDark,
                      dimmed: !partnerLive && !partnerElsewhere,
                    ),
                    if (partnerLive)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: const Color(0xFF22C55E),
                            shape: BoxShape.circle,
                            border: Border.all(color: palette.cardBackground, width: 2),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  partnerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  partnerStatus,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 10.5, color: palette.secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatLastSeen(int hbMs, int serverNow) {
    if (hbMs <= 0) return 'Offline';
    final diff = Duration(milliseconds: (serverNow - hbMs).clamp(0, 999999999));
    if (diff.inMinutes < 1) return 'Last seen just now';
    if (diff.inMinutes < 60) return 'Last seen ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Last seen ${diff.inHours}h ago';
    return 'Last seen ${diff.inDays}d ago';
  }

  Widget _buildSkeletonGrid(ThemePalette palette, bool isDark) {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 0.78,
      children: List.generate(
        4,
        (_) => EditorialCard(
          padding: const EdgeInsets.all(12),
          radius: 18,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: palette.subtleFillColor(isDark),
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                height: 12,
                width: 90,
                decoration: BoxDecoration(
                  color: palette.subtleFillColor(isDark),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
              const SizedBox(height: 6),
              Container(
                height: 10,
                width: 60,
                decoration: BoxDecoration(
                  color: palette.subtleFillColor(isDark),
                  borderRadius: BorderRadius.circular(6),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGamesGrid({
    required BuildContext context,
    required ThemePalette palette,
    required bool isDark,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
    required String spaceId,
    required bool partnerLive,
    required Map<String, dynamic> lobbies,
    required Map<String, dynamic> stats,
  }) {
    final h2h = stats['h2h'] is Map
        ? Map<String, dynamic>.from(stats['h2h'] as Map)
        : const <String, dynamic>{};
    final syncScore = (stats['mindMeldSyncScore'] as num?)?.toInt() ?? 0;
    final syncLevel = MindMeldLevels.currentForScore(syncScore);

    String recordFor(String gameId) {
      final g = h2h[gameId] is Map
          ? Map<String, dynamic>.from(h2h[gameId] as Map)
          : const <String, dynamic>{};
      final mine = (g[myUid] as num?)?.toInt() ?? 0;
      final theirs = (g[partnerUid] as num?)?.toInt() ?? 0;
      return '$mine to $theirs';
    }

    ({String badge, String cta, String? matchId, bool isHost}) stateFor(String gameId) {
      final raw = lobbies[gameId];
      if (raw is! Map) {
        return (badge: 'New', cta: 'Invite to play', matchId: null, isHost: false);
      }
      final m = Map<String, dynamic>.from(raw);
      final status = m['status']?.toString() ?? 'waiting';
      final hostUid = m['hostUid']?.toString() ?? '';
      final matchId = m['matchId']?.toString();
      if (status == 'active' && matchId != null && matchId.isNotEmpty) {
        return (badge: 'Your turn', cta: 'Resume', matchId: matchId, isHost: hostUid == myUid);
      }
      if (hostUid == myUid) {
        return (badge: 'Waiting', cta: 'Waiting...', matchId: null, isHost: true);
      }
      return (badge: 'Invited', cta: 'Join', matchId: null, isHost: false);
    }

    final tgState = stateFor('territory_grid');
    final heistState = stateFor('heist');
    final mmState = stateFor('mind_meld');

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 0.74,
      children: [
        _GameHubTile(
          title: 'Territory Grid',
          tagline: '7×7 encirclement duel',
          imageAsset: 'assets/games/territory_grid.jpg',
          badge: tgState.badge,
          recordLine: recordFor('territory_grid'),
          ctaLabel: tgState.cta,
          soloBadge: _soloBestBadges['territory_grid'],
          palette: palette,
          isDark: isDark,
          onSoloTap: () => _launchSoloGame(
            gameId: 'territory_grid',
            gameTitle: 'Territory Grid',
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
          ),
          onTap: () => _handleGameTap(
            gameId: 'territory_grid',
            gameTitle: 'Territory Grid',
            lobby: lobbies['territory_grid'] is Map
                ? Map<String, dynamic>.from(lobbies['territory_grid'] as Map)
                : null,
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
            spaceId: spaceId,
            partnerLive: partnerLive,
          ),
        ),
        _GameHubTile(
          title: 'Heist',
          tagline: 'Hidden-info mansion duel',
          imageAsset: 'assets/games/heist.jpg',
          badge: heistState.badge,
          recordLine: recordFor('heist'),
          ctaLabel: heistState.cta,
          soloBadge: _soloBestBadges['heist'],
          palette: palette,
          isDark: isDark,
          onSoloTap: () => _launchSoloGame(
            gameId: 'heist',
            gameTitle: 'Heist',
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
          ),
          onTap: () => _handleGameTap(
            gameId: 'heist',
            gameTitle: 'Heist',
            lobby: lobbies['heist'] is Map
                ? Map<String, dynamic>.from(lobbies['heist'] as Map)
                : null,
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
            spaceId: spaceId,
            partnerLive: partnerLive,
          ),
        ),
        _GameHubTile(
          title: 'Mind Meld',
          tagline: 'Think the same word',
          imageAsset: 'assets/games/mind_meld.jpg',
          badge: mmState.badge,
          recordLine: syncLevel.name,
          ctaLabel: mmState.cta,
          soloBadge: _soloBestBadges['mind_meld'],
          palette: palette,
          isDark: isDark,
          onSoloTap: () => _launchSoloGame(
            gameId: 'mind_meld',
            gameTitle: 'Mind Meld',
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
          ),
          onTap: () => _handleGameTap(
            gameId: 'mind_meld',
            gameTitle: 'Mind Meld',
            lobby: lobbies['mind_meld'] is Map
                ? Map<String, dynamic>.from(lobbies['mind_meld'] as Map)
                : null,
            myUid: myUid,
            myName: myName,
            partnerUid: partnerUid,
            partnerName: partnerName,
            spaceId: spaceId,
            partnerLive: partnerLive,
          ),
        ),
        _GameHubTile(
          title: 'Coming soon',
          tagline: 'Co-op dungeon quest',
          imageAsset: 'assets/games/dungeon_locked.jpg',
          badge: 'Locked',
          recordLine: 'Dungeon',
          ctaLabel: 'Locked',
          locked: true,
          palette: palette,
          isDark: isDark,
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('The Dungeon adventure is locked for a future chapter 🔒'),
                duration: Duration(seconds: 2),
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
      ],
    );
  }

  Future<void> _handleGameTap({
    required String gameId,
    required String gameTitle,
    required Map<String, dynamic>? lobby,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
    required String spaceId,
    required bool partnerLive,
  }) async {
    HapticFeedback.lightImpact();
    if (myUid.isEmpty) return;

    final status = lobby?['status']?.toString();
    final activeMatchId = lobby?['matchId']?.toString();

    if (status == 'active' && activeMatchId != null && activeMatchId.isNotEmpty) {
      _openGameScreen(
        gameId: gameId,
        matchId: activeMatchId,
        myUid: myUid,
        myName: myName,
        partnerUid: partnerUid,
        partnerName: partnerName,
      );
      return;
    }

    if (lobby == null) {
      try {
        await _rtdb
            .openLobby(
              gameId: gameId,
              hostUid: myUid,
              hostName: myName,
              spaceId: spaceId,
              partnerIsLiveInPlayroom: partnerLive,
            )
            .timeout(const Duration(seconds: 6));
      } catch (e) {
        if (!mounted) return;
        final theme = context.read<ThemeProvider>();
        final palette = theme.currentPalette;
        final isDark = theme.isDark;
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: palette.cardBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
              side: BorderSide(color: palette.crispBorderColor(isDark)),
            ),
            title: Text(
              gameTitle,
              style: TextStyle(fontFamily: 'serif', color: palette.primaryText),
            ),
            content: Text(
              'Live Firebase RTDB lobby could not connect ($e).\n\n'
              'An invite notification was still sent to $partnerName. '
              'Make sure firebase_rtdb.rules.json is deployed and both UIDs are added under games/config/players in Firebase Console.\n\n'
              'You can also open Practice / Tutorial mode right now!',
              style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text('Close', style: TextStyle(color: palette.secondaryText)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: palette.onAccentText,
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  _openGameScreen(
                    gameId: gameId,
                    matchId: 'tutorial',
                    myUid: myUid,
                    myName: myName,
                    partnerUid: partnerUid,
                    partnerName: partnerName,
                    startTutorial: true,
                  );
                },
                child: const Text('Play Tutorial'),
              ),
            ],
          ),
        );
        return;
      }
    }

    if (!mounted) return;
    _showLobbyDialog(
      gameId: gameId,
      gameTitle: gameTitle,
      myUid: myUid,
      myName: myName,
      partnerUid: partnerUid,
      partnerName: partnerName,
    );
  }

  void _showLobbyDialog({
    required String gameId,
    required String gameTitle,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
  }) {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        final theme = ctx.watch<ThemeProvider>();
        final palette = theme.currentPalette;
        final isDark = theme.isDark;
        return StreamBuilder<Map<String, dynamic>?>(
          stream: _rtdb.streamLobby(gameId),
          builder: (ctx, snap) {
            final lobby = snap.data;
            if (lobby == null) {
              return AlertDialog(
                backgroundColor: palette.cardBackground,
                title: Text(gameTitle, style: TextStyle(color: palette.primaryText, fontFamily: 'serif')),
                content: Text('Lobby closed.', style: TextStyle(color: palette.secondaryText)),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text('Close', style: TextStyle(color: palette.accentColor)),
                  ),
                ],
              );
            }

            final status = lobby['status']?.toString() ?? 'waiting';
            final matchId = lobby['matchId']?.toString();
            if (status == 'active' && matchId != null && matchId.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _openGameScreen(
                  gameId: gameId,
                  matchId: matchId,
                  myUid: myUid,
                  myName: myName,
                  partnerUid: partnerUid,
                  partnerName: partnerName,
                );
              });
            }

            final readyMap = lobby['ready'] is Map
                ? Map<String, dynamic>.from(lobby['ready'] as Map)
                : const <String, dynamic>{};
            final myReady = readyMap[myUid] == true;
            final partnerReady = readyMap[partnerUid] == true;

            return AlertDialog(
              backgroundColor: palette.cardBackground,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: palette.crispBorderColor(isDark)),
              ),
              title: Text(
                '$gameTitle Lobby',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontWeight: FontWeight.bold,
                  color: palette.primaryText,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    partnerReady
                        ? '$partnerName is ready!'
                        : 'Waiting for $partnerName to join & tap Ready (5m timeout)...',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: palette.secondaryText, fontSize: 13),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _LobbyReadyChip(
                        name: myName,
                        ready: myReady,
                        palette: palette,
                        isDark: isDark,
                      ),
                      _LobbyReadyChip(
                        name: partnerName,
                        ready: partnerReady,
                        palette: palette,
                        isDark: isDark,
                      ),
                    ],
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    await _rtdb.cancelLobby(gameId);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: Text('Cancel', style: TextStyle(color: palette.secondaryText)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: palette.onAccentText,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () async {
                    final nextReady = !myReady;
                    await _rtdb.setLobbyReady(gameId, myUid, nextReady);
                    if (nextReady && partnerReady) {
                      final seed = _rtdb.serverNowMs & 0x7FFFFFFF;
                      final hostUid = lobby['hostUid']?.toString() ?? myUid;
                      final playerA = hostUid;
                      final playerB = hostUid == myUid ? partnerUid : myUid;
                      final newMatchId = await _rtdb.createMatch(
                        gameId: gameId,
                        playerA: playerA,
                        playerB: playerB,
                        seed: seed,
                      );
                      await _rtdb.attachMatchToLobby(gameId, newMatchId);
                    }
                  },
                  child: Text(myReady ? 'Unready' : 'Ready to Play'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _launchSoloGame({
    required String gameId,
    required String gameTitle,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
  }) async {
    final config = await SoloModeSheet.show(
      context,
      gameId: gameId,
      gameTitle: gameTitle,
    );
    if (config == null || !mounted) return;
    final uid = myUid.isNotEmpty ? myUid : 'local_player';
    Widget screen;
    switch (gameId) {
      case 'territory_grid':
        screen = TerritoryGridScreen(
          matchId: 'solo',
          myUid: uid,
          myName: myName,
          partnerUid: 'bot_territory_grid',
          partnerName: 'Grid Bot',
          soloDifficulty: config.difficulty,
        );
        break;
      case 'heist':
        screen = HeistScreen(
          matchId: 'solo',
          myUid: uid,
          myName: myName,
          partnerUid: 'bot_heist',
          partnerName: 'Mansion Bot',
          soloDifficulty: config.difficulty,
        );
        break;
      case 'mind_meld':
      default:
        screen = MindMeldScreen(
          matchId: 'solo',
          myUid: uid,
          myName: myName,
          partnerUid: 'bot_mind_meld',
          partnerName: 'Mind Bot',
          soloConfig: config,
        );
        break;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen)).then((_) {
      if (mounted) unawaited(_refreshSoloBadges());
    });
  }

  void _showGraphicsSettingsSheet(ThemePalette palette, bool isDark) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final quality = SoloStatsService.graphicsQuality.value;
          final reduced = SoloStatsService.reducedMotion.value;
          return Container(
            padding: EdgeInsets.fromLTRB(
              20,
              16,
              20,
              MediaQuery.of(ctx).viewPadding.bottom + 20,
            ),
            decoration: BoxDecoration(
              color: palette.cardBackground,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border.all(color: palette.crispBorderColor(isDark)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Playroom Graphics & Motion',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Adjusts visual effects and animation complexity without changing any game rules.',
                  style: TextStyle(fontSize: 12, color: palette.secondaryText),
                ),
                const SizedBox(height: 14),
                Row(
                  children: PlayroomGraphicsQuality.values.map((q) {
                    final sel = quality == q;
                    final label = switch (q) {
                      PlayroomGraphicsQuality.auto => 'Auto',
                      PlayroomGraphicsQuality.high => 'High',
                      PlayroomGraphicsQuality.batterySaver => 'Battery Saver',
                    };
                    return Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          right: q == PlayroomGraphicsQuality.batterySaver ? 0 : 8,
                        ),
                        child: GestureDetector(
                          onTap: () async {
                            await SoloStatsService.setGraphicsQuality(q);
                            setSheetState(() {});
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color: sel
                                  ? palette.accentColor.withValues(alpha: 0.18)
                                  : palette.flatSurfaceColor(isDark),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: sel
                                    ? palette.accentColor
                                    : palette.crispBorderColor(isDark),
                              ),
                            ),
                            child: Center(
                              child: Text(
                                label,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: sel ? palette.accentColor : palette.primaryText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: reduced,
                  activeTrackColor: palette.accentColor,
                  title: Text(
                    'Reduced Motion',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryText,
                    ),
                  ),
                  subtitle: Text(
                    'Shortens board transitions and disables extra glow pulses',
                    style: TextStyle(fontSize: 11.5, color: palette.secondaryText),
                  ),
                  onChanged: (v) async {
                    await SoloStatsService.setReducedMotion(v);
                    setSheetState(() {});
                  },
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: SoloStatsService.soundEnabled.value,
                  activeTrackColor: palette.accentColor,
                  title: Text(
                    'Sound Effects',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: palette.primaryText,
                    ),
                  ),
                  subtitle: Text(
                    'Tactile clicks on moves, locks & reveals',
                    style: TextStyle(fontSize: 11.5, color: palette.secondaryText),
                  ),
                  onChanged: (v) async {
                    await SoloStatsService.setSoundEnabled(v);
                    setSheetState(() {});
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _openGameScreen({
    required String gameId,
    required String matchId,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
    bool startTutorial = false,
  }) {
    Widget screen;
    switch (gameId) {
      case 'territory_grid':
        screen = TerritoryGridScreen(
          matchId: matchId,
          myUid: myUid,
          myName: myName,
          partnerUid: partnerUid,
          partnerName: partnerName,
          startInTutorial: startTutorial,
        );
        break;
      case 'heist':
        screen = HeistScreen(
          matchId: matchId,
          myUid: myUid,
          myName: myName,
          partnerUid: partnerUid,
          partnerName: partnerName,
          startInTutorial: startTutorial,
        );
        break;
      case 'mind_meld':
      default:
        screen = MindMeldScreen(
          matchId: matchId,
          myUid: myUid,
          myName: myName,
          partnerUid: partnerUid,
          partnerName: partnerName,
          startInTutorial: startTutorial,
        );
        break;
    }
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen)).then((_) {
      if (mounted) unawaited(_refreshSoloBadges());
    });
  }

  Widget _buildLeaderboardCard({
    required ThemePalette palette,
    required bool isDark,
    required String myUid,
    required String myName,
    required String? myAvatar,
    required String partnerUid,
    required String partnerName,
    required String? partnerAvatar,
    required Map<String, dynamic> stats,
  }) {
    final now = DateTime.fromMillisecondsSinceEpoch(_rtdb.serverNowMs).toUtc();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final weekKey =
        'weekly_${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';

    final bucketKey = _weeklyLeaderboard ? weekKey : 'allTime';
    final bucket = stats[bucketKey] is Map
        ? Map<String, dynamic>.from(stats[bucketKey] as Map)
        : const <String, dynamic>{};

    final myStats = bucket[myUid] is Map
        ? Map<String, dynamic>.from(bucket[myUid] as Map)
        : const <String, dynamic>{};
    final pStats = bucket[partnerUid] is Map
        ? Map<String, dynamic>.from(bucket[partnerUid] as Map)
        : const <String, dynamic>{};

    final myPts = (myStats['points'] as num?)?.toInt() ?? 0;
    final pPts = (pStats['points'] as num?)?.toInt() ?? 0;
    final myWins = (myStats['wins'] as num?)?.toInt() ?? 0;
    final pWins = (pStats['wins'] as num?)?.toInt() ?? 0;

    final streakUid = stats['streakUid']?.toString();
    final streakCount = (stats['streakCount'] as num?)?.toInt() ?? 0;

    final syncScore = (stats['mindMeldSyncScore'] as num?)?.toInt() ?? 0;
    final currentLvl = MindMeldLevels.currentForScore(syncScore);
    final nextLvl = MindMeldLevels.nextForScore(syncScore);
    final lvlProgress = nextLvl == null
        ? 1.0
        : ((syncScore - currentLvl.minScore) /
                (nextLvl.minScore - currentLvl.minScore))
            .clamp(0.0, 1.0);

    final totalWins = myWins + pWins;
    final myWinRatio = totalWins == 0 ? 0.5 : (myWins / totalWins).clamp(0.15, 0.85);
    final hasAnyRivalry = myPts > 0 || pPts > 0 || totalWins > 0;

    return EditorialCard(
      padding: const EdgeInsets.all(16),
      radius: 20,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Leaderboard',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: palette.subtleFillColor(isDark),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: palette.crispBorderColor(isDark)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _SegmentChip(
                      label: 'This week',
                      selected: _weeklyLeaderboard,
                      palette: palette,
                      onTap: () => setState(() => _weeklyLeaderboard = true),
                    ),
                    _SegmentChip(
                      label: 'All time',
                      selected: !_weeklyLeaderboard,
                      palette: palette,
                      onTap: () => setState(() => _weeklyLeaderboard = false),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (!hasAnyRivalry)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'No rivalry yet. Pick a game.',
                style: TextStyle(color: palette.secondaryText, fontSize: 13),
              ),
            )
          else ...[
            GestureDetector(
              onTap: () => _showPointsBreakdown(
                palette: palette,
                isDark: isDark,
                myName: myName,
                partnerName: partnerName,
                myStats: myStats,
                pStats: pStats,
              ),
              child: Row(
                children: [
                  _LeaderPlayerColumn(
                    name: myName,
                    avatarUrl: myAvatar,
                    points: myPts,
                    wins: myWins,
                    isLeader: myPts > pPts,
                    hasStreak: streakUid == myUid && streakCount >= 2,
                    streakCount: streakCount,
                    palette: palette,
                    isDark: isDark,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(99),
                            child: SizedBox(
                              height: 8,
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: (myWinRatio * 100).round(),
                                    child: Container(color: palette.accentColor),
                                  ),
                                  Expanded(
                                    flex: ((1 - myWinRatio) * 100).round(),
                                    child: Container(
                                      color: palette.secondaryText.withValues(alpha: 0.35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            '$myWins – $pWins wins · Tap for breakdown',
                            style: TextStyle(fontSize: 10.5, color: palette.secondaryText),
                          ),
                        ],
                      ),
                    ),
                  ),
                  _LeaderPlayerColumn(
                    name: partnerName,
                    avatarUrl: partnerAvatar,
                    points: pPts,
                    wins: pWins,
                    isLeader: pPts > myPts,
                    hasStreak: streakUid == partnerUid && streakCount >= 2,
                    streakCount: streakCount,
                    palette: palette,
                    isDark: isDark,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          Divider(color: palette.crispBorderColor(isDark), height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.psychology_alt_rounded, size: 16, color: palette.accentColor),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Mind Meld Sync: $syncScore pts · ${currentLvl.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: palette.primaryText,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: lvlProgress,
              minHeight: 5,
              backgroundColor: palette.mutedTrackColor(isDark),
              valueColor: AlwaysStoppedAnimation<Color>(palette.accentColor),
            ),
          ),
        ],
      ),
    );
  }

  void _showPointsBreakdown({
    required ThemePalette palette,
    required bool isDark,
    required String myName,
    required String partnerName,
    required Map<String, dynamic> myStats,
    required Map<String, dynamic> pStats,
  }) {
    final myByGame = myStats['byGame'] is Map
        ? Map<String, dynamic>.from(myStats['byGame'] as Map)
        : const <String, dynamic>{};
    final pByGame = pStats['byGame'] is Map
        ? Map<String, dynamic>.from(pStats['byGame'] as Map)
        : const <String, dynamic>{};

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: palette.crispBorderColor(isDark)),
        ),
        title: Text(
          'League Points Breakdown',
          style: TextStyle(fontFamily: 'serif', color: palette.primaryText),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _breakdownRow(
              'Territory Grid',
              (myByGame['territory_grid'] as num?)?.toInt() ?? 0,
              (pByGame['territory_grid'] as num?)?.toInt() ?? 0,
              myName,
              partnerName,
              palette,
            ),
            const SizedBox(height: 8),
            _breakdownRow(
              'Heist',
              (myByGame['heist'] as num?)?.toInt() ?? 0,
              (pByGame['heist'] as num?)?.toInt() ?? 0,
              myName,
              partnerName,
              palette,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Close', style: TextStyle(color: palette.accentColor)),
          ),
        ],
      ),
    );
  }

  Widget _breakdownRow(
    String game,
    int a,
    int b,
    String myName,
    String partnerName,
    ThemePalette palette,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(game, style: TextStyle(fontWeight: FontWeight.w600, color: palette.primaryText)),
        Text('$myName: $a  ·  $partnerName: $b', style: TextStyle(color: palette.secondaryText, fontSize: 12.5)),
      ],
    );
  }

  Widget _buildHowToPlayRow({
    required BuildContext context,
    required ThemePalette palette,
    required bool isDark,
    required String myUid,
    required String myName,
    required String partnerUid,
    required String partnerName,
  }) {
    return EditorialCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      radius: 16,
      child: Row(
        children: [
          Icon(Icons.menu_book_rounded, size: 18, color: palette.accentColor),
          const SizedBox(width: 8),
          Text(
            'How to play:',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
              color: palette.primaryText,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Wrap(
              spacing: 8,
              children: [
                _TutorialLinkChip(
                  label: 'Territory Grid',
                  palette: palette,
                  onTap: () => _openGameScreen(
                    gameId: 'territory_grid',
                    matchId: 'tutorial',
                    myUid: myUid,
                    myName: myName,
                    partnerUid: partnerUid,
                    partnerName: partnerName,
                    startTutorial: true,
                  ),
                ),
                _TutorialLinkChip(
                  label: 'Heist',
                  palette: palette,
                  onTap: () => _openGameScreen(
                    gameId: 'heist',
                    matchId: 'tutorial',
                    myUid: myUid,
                    myName: myName,
                    partnerUid: partnerUid,
                    partnerName: partnerName,
                    startTutorial: true,
                  ),
                ),
                _TutorialLinkChip(
                  label: 'Mind Meld',
                  palette: palette,
                  onTap: () => _openGameScreen(
                    gameId: 'mind_meld',
                    matchId: 'tutorial',
                    myUid: myUid,
                    myName: myName,
                    partnerUid: partnerUid,
                    partnerName: partnerName,
                    startTutorial: true,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GameHubTile extends StatelessWidget {
  final String title;
  final String tagline;
  final String imageAsset;
  final String badge;
  final String recordLine;
  final String ctaLabel;
  final bool locked;
  final ThemePalette palette;
  final bool isDark;
  final VoidCallback onTap;
  final VoidCallback? onSoloTap;
  final String? soloBadge;

  const _GameHubTile({
    required this.title,
    required this.tagline,
    required this.imageAsset,
    required this.badge,
    required this.recordLine,
    required this.ctaLabel,
    this.locked = false,
    required this.palette,
    required this.isDark,
    required this.onTap,
    this.onSoloTap,
    this.soloBadge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: EditorialCard(
        padding: const EdgeInsets.all(10),
        radius: 18,
        child: Opacity(
          opacity: locked ? 0.68 : 1.0,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.asset(imageAsset, fit: BoxFit.cover),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: palette.cardBackground.withValues(alpha: 0.90),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                            color: palette.primaryText,
                          ),
                        ),
                      ),
                    ),
                    if (!locked && onSoloTap != null)
                      Positioned(
                        top: 6,
                        left: 6,
                        child: GestureDetector(
                          onTap: onSoloTap,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: palette.cardBackground.withValues(alpha: 0.92),
                              borderRadius: BorderRadius.circular(99),
                              border: Border.all(color: palette.accentColor.withValues(alpha: 0.65)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.smart_toy_outlined, size: 10, color: palette.accentColor),
                                const SizedBox(width: 3),
                                Text(
                                  soloBadge != null ? 'Solo · $soloBadge' : 'Solo',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.bold,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (locked)
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: palette.cardBackground.withValues(alpha: 0.88),
                          ),
                          child: Icon(Icons.lock_rounded, color: palette.primaryText, size: 22),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 14.5,
                  fontWeight: FontWeight.bold,
                  color: palette.primaryText,
                ),
              ),
              Text(
                tagline,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10.5, color: palette.secondaryText),
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      recordLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: palette.secondaryText,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: locked
                          ? palette.subtleFillColor(isDark)
                          : palette.accentColor,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      ctaLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                        color: locked ? palette.secondaryText : palette.onAccentText,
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
  }
}

class _AvatarBadge extends StatelessWidget {
  final String? avatarUrl;
  final String name;
  final double size;
  final ThemePalette palette;
  final bool isDark;
  final bool dimmed;

  const _AvatarBadge({
    required this.avatarUrl,
    required this.name,
    required this.size,
    required this.palette,
    required this.isDark,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    return Opacity(
      opacity: dimmed ? 0.55 : 1.0,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: palette.subtleFillColor(isDark),
          border: Border.all(color: palette.crispBorderColor(isDark), width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: avatarUrl != null && avatarUrl!.isNotEmpty
            ? CachedNetworkImage(
                imageUrl: avatarUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => Center(
                  child: Text(
                    initial,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: palette.primaryText,
                    ),
                  ),
                ),
              )
            : Center(
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
              ),
      ),
    );
  }
}

class _LobbyReadyChip extends StatelessWidget {
  final String name;
  final bool ready;
  final ThemePalette palette;
  final bool isDark;

  const _LobbyReadyChip({
    required this.name,
    required this.ready,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: ready
            ? palette.accentColor.withValues(alpha: 0.18)
            : palette.subtleFillColor(isDark),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: ready ? palette.accentColor : palette.crispBorderColor(isDark),
        ),
      ),
      child: Column(
        children: [
          Icon(
            ready ? Icons.check_circle_rounded : Icons.hourglass_top_rounded,
            size: 18,
            color: ready ? palette.accentColor : palette.secondaryText,
          ),
          const SizedBox(height: 4),
          Text(
            name,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: palette.primaryText,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ThemePalette palette;
  final VoidCallback onTap;

  const _SegmentChip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? palette.accentColor : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? palette.onAccentText : palette.secondaryText,
          ),
        ),
      ),
    );
  }
}

class _LeaderPlayerColumn extends StatelessWidget {
  final String name;
  final String? avatarUrl;
  final int points;
  final int wins;
  final bool isLeader;
  final bool hasStreak;
  final int streakCount;
  final ThemePalette palette;
  final bool isDark;

  const _LeaderPlayerColumn({
    required this.name,
    required this.avatarUrl,
    required this.points,
    required this.wins,
    required this.isLeader,
    required this.hasStreak,
    required this.streakCount,
    required this.palette,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            _AvatarBadge(
              avatarUrl: avatarUrl,
              name: name,
              size: 38,
              palette: palette,
              isDark: isDark,
            ),
            if (isLeader)
              const Positioned(
                top: -8,
                right: -4,
                child: Text('👑', style: TextStyle(fontSize: 13)),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '$points pts',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12.5,
            color: palette.primaryText,
          ),
        ),
        if (hasStreak)
          Text(
            '🔥 $streakCount',
            style: TextStyle(fontSize: 10, color: palette.accentColor),
          ),
      ],
    );
  }
}

class _TutorialLinkChip extends StatelessWidget {
  final String label;
  final ThemePalette palette;
  final VoidCallback onTap;

  const _TutorialLinkChip({
    required this.label,
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: palette.accentColor,
          decoration: TextDecoration.underline,
        ),
      ),
    );
  }
}
