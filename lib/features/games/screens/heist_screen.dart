import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:games_core/games_core.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../services/playroom_rtdb_service.dart';
import '../solo/solo_stats_service.dart';
import '../widgets/playroom_fx.dart';

class HeistScreen extends StatefulWidget {
  final String matchId;
  final String myUid;
  final String myName;
  final String partnerUid;
  final String partnerName;
  final bool startInTutorial;
  final BotDifficulty? soloDifficulty;

  const HeistScreen({
    super.key,
    required this.matchId,
    required this.myUid,
    required this.myName,
    required this.partnerUid,
    required this.partnerName,
    this.startInTutorial = false,
    this.soloDifficulty,
  });

  @override
  State<HeistScreen> createState() => _HeistScreenState();
}

class _HeistScreenState extends State<HeistScreen> {
  final _rtdb = PlayroomRtdbService.instance;

  Map<String, dynamic>? _meta;
  StreamSubscription? _metaSub;
  StreamSubscription? _locksSub;
  StreamSubscription? _movesSub;

  int _round = 1;
  int _turn = 1;
  int _seed = 1;
  String _playerA = '';
  String _playerB = '';

  int _totalScoreA = 0;
  int _totalScoreB = 0;
  int _patrolRoom = HeistConstants.entranceRoom;

  // Thief private state
  int? _treasureRoom;
  int _thiefRoom = HeistConstants.entranceRoom;
  bool _hasTreasure = false;
  int _decoysLeft = HeistConstants.decoyUses;
  int _hidesLeft = HeistConstants.hideUses;
  int _dashesLeft = HeistConstants.dashUses;
  final List<int> _thiefTrail = [HeistConstants.entranceRoom];
  final List<HeistThiefAction> _thiefTurnLog = [];

  // Guard private state
  final Set<int> _cameras = {};
  final Set<int> _suspectPins = {};
  int? _selectedCameraCheck;
  final List<HeistGuardAction> _guardTurnLog = [];
  int? _pendingDecoyAlertRoom;

  // Turn UI state
  bool _setupDone = false;
  bool _setupLocked = false;
  int? _pendingMoveRoom;
  bool _pendingGrab = false;
  HeistTool? _pendingTool;
  int? _pendingDecoyRoom;
  bool _turnLocked = false;
  bool _resolvingTurn = false;
  String? _banner;
  List<int>? _revealedTrail;
  int? _revealedTreasure;
  bool _matchFinished = false;
  bool _recordedResult = false;
  final List<HeistTurnOutcome> _roundOutcomes = [];

  // Tutorial
  bool _inTutorial = false;
  int _tutStep = 0;

  // Solo mode state
  bool get _isSolo => widget.soloDifficulty != null;
  late SeededRng _soloRng;
  BotProfile? _botProfile;
  int? _alarmQuarter;
  int? _cameraAlertRoom;
  int _burstKey = 0;
  Offset _burstCenter = const Offset(0.5, 0.5);
  Color? _burstColor;

  @override
  void initState() {
    super.initState();
    unawaited(SoloStatsService.ensureLoaded());
    if (widget.startInTutorial || widget.matchId == 'tutorial') {
      _startTutorial();
    } else if (_isSolo) {
      _startSoloMatch();
    } else {
      _bindMatch();
    }
  }

  void _startSoloMatch({int? customSeed}) {
    final diff = widget.soloDifficulty ?? BotDifficulty.medium;
    _botProfile = BotProfile.forGame(gameId: 'heist', difficulty: diff);
    _seed = customSeed ?? DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;
    _soloRng = SeededRng(_seed);
    _playerA = widget.myUid;
    _playerB = _botProfile!.id;
    _round = 1;
    _totalScoreA = 0;
    _totalScoreB = 0;
    _matchFinished = false;
    _recordedResult = false;
    _resetSoloRoundState();
  }

  void _resetSoloRoundState() {
    _turn = 1;
    _patrolRoom = HeistConstants.entranceRoom;
    _thiefRoom = HeistConstants.entranceRoom;
    _hasTreasure = false;
    _decoysLeft = HeistConstants.decoyUses;
    _hidesLeft = HeistConstants.hideUses;
    _dashesLeft = HeistConstants.dashUses;
    _cameras.clear();
    _suspectPins.clear();
    _selectedCameraCheck = null;
    _pendingMoveRoom = null;
    _pendingGrab = false;
    _pendingTool = null;
    _pendingDecoyRoom = null;
    _setupDone = false;
    _setupLocked = false;
    _turnLocked = false;
    _alarmQuarter = null;
    _cameraAlertRoom = null;
    _revealedTrail = null;
    _revealedTreasure = null;
    _treasureRoom = null;

    if (!_amThief) {
      // Bot is Thief: pre-select hidden treasure room
      _treasureRoom = HeistBot.chooseTreasureRoom(
        plan: _plan,
        difficulty: widget.soloDifficulty!,
        rng: _soloRng,
      );
      _banner = 'Round $_round: You are Guard! Place 3 security cameras.';
    } else {
      _banner = 'Round $_round: You are Thief! Pick a secret treasure room.';
    }
    if (mounted) setState(() {});
  }

  void _startTutorial() {
    setState(() {
      _inTutorial = true;
      _tutStep = 0;
      _round = 1;
      _turn = 1;
      _seed = 77;
      _playerA = widget.myUid;
      _playerB = 'bot';
      _setupDone = true;
      _treasureRoom = 14;
      _thiefRoom = 0;
      _patrolRoom = 1;
      _banner = 'Tutorial: You are the Thief! Tap an adjacent room to sneak closer to the gold star.';
    });
  }

  void _bindMatch() {
    _metaSub = _rtdb.streamMatchMeta(widget.matchId).listen((meta) {
      if (!mounted || meta == null) return;
      _meta = meta;
      _playerA = meta['playerA']?.toString() ?? widget.myUid;
      _playerB = meta['playerB']?.toString() ?? widget.partnerUid;
      _seed = (meta['seed'] as num?)?.toInt() ?? 1;
      _round = (meta['round'] as num?)?.toInt() ?? 1;
      _turn = (meta['turnNumber'] as num?)?.toInt() ?? 1;
      _totalScoreA = (meta['scoreA'] as num?)?.toInt() ?? 0;
      _totalScoreB = (meta['scoreB'] as num?)?.toInt() ?? 0;
      _patrolRoom = (meta['patrolRoom'] as num?)?.toInt() ?? HeistConstants.entranceRoom;
      _setupDone = meta['setupDone_r$_round'] == true;
      _matchFinished = meta['status'] == 'finished';
      _bindTurnLocks();
      setState(() {});
    });

    _movesSub = _rtdb.streamMatchMoves(widget.matchId).listen((moves) {
      if (!mounted) return;
      // Listen for round outcomes published by thief referee
      final roundKey = _round * 100 + _turn;
      if (moves.containsKey(roundKey)) {
        final m = moves[roundKey]!;
        _onOutcomePublished(m);
      }
    });
  }

  void _bindTurnLocks() {
    final key = _setupDone ? 'heist_r${_round}_t$_turn' : 'heist_setup_r$_round';
    _locksSub?.cancel();
    _locksSub = _rtdb.streamLocks(widget.matchId, key).listen((locks) async {
      if (!mounted || _resolvingTurn) return;
      if (locks[_playerA] == true && locks[_playerB] == true) {
        _resolvingTurn = true;
        if (!_setupDone) {
          if (widget.myUid == _playerA) {
            await _rtdb.updateMatchMeta(widget.matchId, {
              'setupDone_r$_round': true,
              'turnNumber': 1,
              'patrolRoom': HeistConstants.entranceRoom,
              'roundEnded': false,
            });
          }
          _setupLocked = false;
        } else {
          await _resolveSimultaneousTurn();
        }
        _resolvingTurn = false;
      }
    });
  }

  bool get _amThief {
    if (_inTutorial) return true;
    // Rounds 1 & 3: playerA is thief; Rounds 2 & 4: playerB is thief; Round 5 coin flip
    if (_round == 5) {
      final aIsThief = SeededRng(_seed ^ 0x5555).nextBool();
      return aIsThief ? widget.myUid == _playerA : widget.myUid == _playerB;
    }
    final aIsThief = _round.isOdd;
    return aIsThief ? widget.myUid == _playerA : widget.myUid == _playerB;
  }

  HeistFloorPlan get _plan => HeistFloorPlans.forSeedAndRound(_seed, _round);

  Future<void> _resolveSimultaneousTurn() async {
    final turnKey = 'heist_r${_round}_t$_turn';
    final thiefUid = _amThief ? widget.myUid : widget.partnerUid;
    final guardUid = _amThief ? widget.partnerUid : widget.myUid;

    if (_amThief) {
      // Thief phone acts as referee for secret state
      final gSec = await _rtdb.readSecret(
        matchId: widget.matchId,
        uid: guardUid,
        turnKey: turnKey,
      );
      final tSec = await _rtdb.readSecret(
        matchId: widget.matchId,
        uid: thiefUid,
        turnKey: turnKey,
      );
      if (gSec == null || tSec == null || _treasureRoom == null) return;

      final gAction = HeistGuardAction(
        patrolTargetRoom: (gSec['patrol'] as num?)?.toInt() ?? _patrolRoom,
        cameraCheckRoom: (gSec['cam'] as num?)?.toInt(),
      );
      final toolName = tSec['tool']?.toString();
      final tool = toolName != null
          ? HeistTool.values
              .cast<HeistTool?>()
              .firstWhere((e) => e?.name == toolName, orElse: () => null)
          : null;
      final tAction = HeistThiefAction(
        targetRoom: (tSec['room'] as num?)?.toInt() ?? _thiefRoom,
        grabTreasure: tSec['grab'] == true,
        tool: tool,
        decoyRoom: (tSec['decoyRoom'] as num?)?.toInt(),
      );

      final outcome = HeistEngine.resolveTurn(
        plan: _plan,
        turnNumber: _turn,
        currentPatrolRoom: _patrolRoom,
        currentThiefRoom: _thiefRoom,
        treasureRoom: _treasureRoom!,
        currentlyHasTreasure: _hasTreasure,
        activeCameras: Set<int>.from(List<int>.generate(36, (i) => i)),
        guardAction: gAction,
        thiefAction: tAction,
      );

      _thiefRoom = outcome.newThiefRoom;
      _hasTreasure = outcome.hasTreasure;
      _thiefTrail.add(_thiefRoom);
      _thiefTurnLog.add(tAction);
      _roundOutcomes.add(outcome);

      final moveSlot = _round * 100 + _turn;
      await _rtdb.updateMatchMeta(widget.matchId, {
        'patrolRoom': outcome.newPatrolRoom,
        'turnNumber': outcome.roundWinnerRole == null ? _turn + 1 : _turn,
      });
      await _rtdb.submitTerritoryMoveTransaction(
        matchId: widget.matchId,
        expectedMoveNumber: (_meta?['moveNumber'] as num?)?.toInt() ?? 0,
        expectedTurnUid: _meta?['currentTurnUid']?.toString() ?? '',
        nextTurnUid: '',
        nextTurnSeconds: HeistConstants.turnTimerSeconds,
        movePayload: {
          'slot': moveSlot,
          'patrolRoom': outcome.newPatrolRoom,
          'caught': outcome.caught,
          'thiefEscaped': outcome.thiefEscaped,
          'turnLimitReached': outcome.turnLimitReached,
          'cameraHit': outcome.cameraHit,
          'checkedCameraRoom': outcome.checkedCameraRoom,
          'alarmQuarter': outcome.alarmQuarter,
          'decoyAlert': outcome.pendingDecoyRoomForNextTurn,
          'winnerRole': outcome.roundWinnerRole,
          'turn': _turn,
        },
      );
    }
  }

  Future<void> _onOutcomePublished(Map<String, dynamic> m) async {
    _turnLocked = false;
    _pendingMoveRoom = null;
    _pendingGrab = false;
    _pendingTool = null;
    _pendingDecoyRoom = null;
    _selectedCameraCheck = null;

    if (m['cameraHit'] == true) {
      _banner = '📸 Camera flash! Guard spotted movement in room ${m['checkedCameraRoom']}!';
    } else if (m['decoyAlert'] != null) {
      _pendingDecoyAlertRoom = (m['decoyAlert'] as num).toInt();
      if (!_amThief) {
        _banner = '⚠️ Motion alert in room $_pendingDecoyAlertRoom!';
      }
    } else if (m['alarmQuarter'] != null) {
      _banner = '🚨 Silent alarm! Treasure grabbed in Quarter ${(m['alarmQuarter'] as num).toInt() + 1}!';
    }

    final winnerRole = m['winnerRole']?.toString();
    if (winnerRole != null) {
      await _finishRound(
        winnerRole: winnerRole,
        turnNumber: (m['turn'] as num?)?.toInt() ?? _turn,
        turnLimitReached: m['turnLimitReached'] == true,
      );
    }
    if (mounted) setState(() {});
  }

  Future<void> _finishRound({
    required String winnerRole,
    required int turnNumber,
    required bool turnLimitReached,
  }) async {
    final pts = HeistEngine.roundPointsForWinner(
      turnNumber: turnNumber,
      turnLimitReached: turnLimitReached,
    );
    final thiefIsA = (_round == 5) ? SeededRng(_seed ^ 0x5555).nextBool() : _round.isOdd;
    final thiefWins = winnerRole == 'thief';
    final aWonRound = thiefWins ? thiefIsA : !thiefIsA;

    final nextA = _totalScoreA + (aWonRound ? pts : 0);
    final nextB = _totalScoreB + (!aWonRound ? pts : 0);

    // Publish private trail/treasure for round-end reveal & replay check
    if (_amThief && _treasureRoom != null) {
      await _rtdb.writePrivateState(
        matchId: widget.matchId,
        uid: widget.myUid,
        data: {
          'treasureRoom': _treasureRoom,
          'trail': _thiefTrail,
        },
      );
    }

    final thiefUid = thiefIsA ? _playerA : _playerB;
    final rev = await _rtdb.readPrivateState(matchId: widget.matchId, uid: thiefUid);
    if (rev != null) {
      _revealedTreasure = (rev['treasureRoom'] as num?)?.toInt();
      final tList = rev['trail'] as List?;
      _revealedTrail = tList?.map((e) => (e as num).toInt()).toList();
    }

    final isFinalRound = (_round >= HeistConstants.baseRounds && nextA != nextB) ||
        _round >= 5;

    if (widget.myUid == _playerA) {
      if (isFinalRound) {
        final league = HeistEngine.leaguePointsForMatch(
          playerA: _playerA,
          playerB: _playerB,
          totalPointsA: nextA,
          totalPointsB: nextB,
        );
        final w = nextA > nextB ? _playerA : (nextB > nextA ? _playerB : null);
        if (!_recordedResult) {
          _recordedResult = true;
          await _rtdb.recordMatchResult(
            matchId: widget.matchId,
            gameId: 'heist',
            playerA: _playerA,
            playerB: _playerB,
            winnerUid: w,
            leaguePointsByUid: league,
            summary: {'scoreA': nextA, 'scoreB': nextB},
          );
          await _rtdb.cancelLobby('heist');
        }
      } else {
        await _rtdb.updateMatchMeta(widget.matchId, {
          'round': _round + 1,
          'turnNumber': 1,
          'scoreA': nextA,
          'scoreB': nextB,
          'setupDone_r${_round + 1}': false,
          'roundEnded': true,
        });
      }
    }

    _banner = '${thiefWins ? "Thief escaped!" : "Guard caught the thief!"} (+$pts pts)';
  }

  @override
  void dispose() {
    _metaSub?.cancel();
    _locksSub?.cancel();
    _movesSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Header
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 18),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Heist · Round $_round/${_round == 5 ? 5 : 4}',
                            style: TextStyle(
                              fontFamily: 'serif',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: palette.primaryText,
                            ),
                          ),
                          Text(
                            '${_amThief ? "You are Thief" : "You are Guard"} · Turn $_turn/15 · ${_plan.name}',
                            style: TextStyle(fontSize: 11, color: palette.secondaryText),
                          ),
                          Text(
                            'Modifier: ${_plan.modifier.title} · ${_plan.modifier.description}',
                            style: TextStyle(fontSize: 10, color: palette.accentColor, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.help_outline_rounded, color: palette.primaryText, size: 20),
                      onPressed: () => PlayroomRulesSheet.show(
                        context,
                        gameId: 'heist',
                        onStartTutorial: _startTutorial,
                      ),
                    ),
                  ],
                ),
              ),

      if (_isSolo)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: palette.flatSurfaceColor(isDark),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: palette.crispBorderColor(isDark)),
            ),
            child: Row(
              children: [
                Icon(Icons.smart_toy_outlined, size: 14, color: palette.accentColor),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_botProfile?.name ?? "Mansion Bot"} · Score: $_totalScoreA – $_totalScoreB',
                    style: TextStyle(fontSize: 11, color: palette.secondaryText),
                  ),
                ),
                GestureDetector(
                  onTap: _startSoloMatch,
                  child: Icon(Icons.refresh_rounded, size: 17, color: palette.primaryText),
                ),
              ],
            ),
          ),
        ),
              if (_banner != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  child: EditorialCard(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    radius: 12,
                    child: Text(
                      _banner!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryText,
                      ),
                    ),
                  ),
                ),

              // 6x6 Dollhouse Floor Plan
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: _buildMansionGrid(palette, isDark),
                    ),
                  ),
                ),
              ),

              _buildControlsBar(palette, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMansionGrid(ThemePalette palette, bool isDark) {
    final plan = _plan;
    return EditorialCard(
      padding: const EdgeInsets.all(8),
      radius: 20,
      child: Stack(
        children: [
          GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: HeistConstants.gridSize,
          crossAxisSpacing: 3,
          mainAxisSpacing: 3,
        ),
        itemCount: HeistConstants.roomCount,
        itemBuilder: (context, room) {
          final isEntrance = room == HeistConstants.entranceRoom;
          final isPatrol = room == _patrolRoom;
          final isThief = _amThief && room == _thiefRoom;
          final isTreasure =
              (_amThief && room == _treasureRoom) || room == _revealedTreasure;
          final isCam = !_amThief && _cameras.contains(room);
          final isPin = !_amThief && _suspectPins.contains(room);
          final isAlerted = _cameraAlertRoom == room;
          final isQuarterAlert =
              _alarmQuarter != null && HeistEngine.quarterForRoom(room) == _alarmQuarter;
          final isReachable = _setupDone &&
              !_matchFinished &&
              !_turnLocked &&
              (_amThief
                  ? HeistEngine.isValidThiefMove(
                      plan: plan,
                      fromRoom: _thiefRoom,
                      action: HeistThiefAction(targetRoom: room, tool: _pendingTool),
                    )
                  : HeistEngine.isValidGuardMove(
                      plan: plan,
                      fromRoom: _patrolRoom,
                      action: HeistGuardAction(patrolTargetRoom: room),
                    ));
          final isSelected = _pendingMoveRoom == room ||
              _selectedCameraCheck == room ||
              (_revealedTrail?.contains(room) == true);

          final r = room ~/ HeistConstants.gridSize;
          final c = room % HeistConstants.gridSize;
          final wallTop = r == 0 || !plan.areConnected(room, room - 6);
          final wallLeft = c == 0 || !plan.areConnected(room, room - 1);
          final wallRight = c == 5 || !plan.areConnected(room, room + 1);
          final wallBottom = r == 5 || !plan.areConnected(room, room + 6);

          final wallColor = palette.primaryText.withValues(alpha: 0.78);
          final doorColor = palette.crispBorderColor(isDark).withValues(alpha: 0.22);

          return GestureDetector(
            onTap: () => _onRoomTap(room),
            onLongPress: () {
              if (!_amThief) {
                HapticFeedback.lightImpact();
                setState(() {
                  if (_suspectPins.contains(room)) {
                    _suspectPins.remove(room);
                  } else {
                    _suspectPins.add(room);
                  }
                });
              }
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              decoration: BoxDecoration(
                color: isAlerted
                    ? const Color(0xFFEF4444).withValues(alpha: 0.28)
                    : isSelected
                        ? palette.accentColor.withValues(alpha: 0.28)
                        : isQuarterAlert
                            ? const Color(0xFFF59E0B).withValues(alpha: 0.14)
                            : isReachable
                                ? palette.accentColor.withValues(alpha: 0.08)
                                : palette.subtleFillColor(isDark),
                borderRadius: BorderRadius.circular(5),
                border: Border(
                  top: BorderSide(color: wallTop ? wallColor : doorColor, width: wallTop ? 2.2 : 0.8),
                  left: BorderSide(color: wallLeft ? wallColor : doorColor, width: wallLeft ? 2.2 : 0.8),
                  right: BorderSide(color: wallRight ? wallColor : doorColor, width: wallRight ? 2.2 : 0.8),
                  bottom: BorderSide(color: wallBottom ? wallColor : doorColor, width: wallBottom ? 2.2 : 0.8),
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (isEntrance)
                    Positioned(
                      top: 1,
                      left: 2,
                      child: Text(
                        'EXIT',
                        style: TextStyle(fontSize: 6.5, fontWeight: FontWeight.bold, color: palette.secondaryText),
                      ),
                    ),
                  if (isTreasure && !_hasTreasure)
                    _HeistVectorIcon(kind: _HeistIconKind.treasure, color: const Color(0xFFD97706)),
                  if (isThief)
                    _HeistVectorIcon(
                      kind: _HeistIconKind.thief,
                      color: _hasTreasure ? const Color(0xFFD97706) : palette.accentColor,
                    ),
                  if (isPatrol) ...[
                    Positioned.fill(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          gradient: RadialGradient(
                            colors: [
                              const Color(0xFF38BDF8).withValues(alpha: 0.28),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                    const _HeistVectorIcon(kind: _HeistIconKind.guard, color: Color(0xFF38BDF8)),
                  ],
                  if (isCam)
                    const Positioned(
                      right: 2,
                      bottom: 2,
                      child: _HeistVectorIcon(kind: _HeistIconKind.camera, color: Color(0xFFF59E0B), size: 9),
                    ),
                  if (isPin)
                    Positioned(
                      left: 2,
                      bottom: 2,
                      child: Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: palette.accentColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
          PlayroomParticleBurst(
            color: _burstColor ?? palette.accentColor,
            normalizedCenter: _burstCenter,
            triggerKey: _burstKey,
          ),
        ],
      ),
    );
  }

  void _onRoomTap(int room) {
    HapticFeedback.selectionClick();
    SoloStatsService.playSfx();
    if (_inTutorial) {
      if (_plan.areConnected(_thiefRoom, room)) {
        setState(() {
          _thiefRoom = room;
          _tutStep++;
          if (_tutStep >= 3) {
            _rtdb.markTutorialCompleted(widget.myUid, 'heist');
            _inTutorial = false;
            _banner = 'Tutorial complete!';
            if (widget.matchId == 'tutorial') Navigator.pop(context);
          } else {
            _banner = 'Great! Move into another connected room (${3 - _tutStep} left).';
          }
        });
      }
      return;
    }

    if (!_setupDone && !_setupLocked) {
      if (room == HeistConstants.entranceRoom) return;
      if (_amThief) {
        setState(() => _treasureRoom = room);
      } else {
        setState(() {
          if (_cameras.contains(room)) {
            _cameras.remove(room);
          } else if (_cameras.length < HeistConstants.cameraCount) {
            _cameras.add(room);
          }
        });
      }
      return;
    }

    if (_turnLocked || _matchFinished) return;

    if (_amThief) {
      if (_pendingTool == HeistTool.decoy && _pendingMoveRoom != null) {
        setState(() => _pendingDecoyRoom = room);
        return;
      }
      final action = HeistThiefAction(targetRoom: room, tool: _pendingTool);
      if (HeistEngine.isValidThiefMove(plan: _plan, fromRoom: _thiefRoom, action: action)) {
        setState(() {
          _pendingMoveRoom = room;
          _pendingGrab = false;
        });
      }
    } else {
      if (_cameras.contains(room)) {
        setState(() => _selectedCameraCheck = room);
        return;
      }
      final action = HeistGuardAction(patrolTargetRoom: room);
      if (HeistEngine.isValidGuardMove(plan: _plan, fromRoom: _patrolRoom, action: action)) {
        setState(() => _pendingMoveRoom = room);
      }
    }
  }

  Widget _buildControlsBar(ThemePalette palette, bool isDark) {
    if (_inTutorial) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: palette.accentColor,
            foregroundColor: palette.onAccentText,
          ),
          onPressed: () {
            _rtdb.markTutorialCompleted(widget.myUid, 'heist');
            if (widget.matchId == 'tutorial') {
              Navigator.pop(context);
            } else {
              setState(() => _inTutorial = false);
            }
          },
          child: const Text('Skip Tutorial'),
        ),
      );
    }

    if (!_setupDone) {
      final readyToLock = _amThief
          ? _treasureRoom != null
          : _cameras.length == HeistConstants.cameraCount;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: EditorialCard(
          padding: const EdgeInsets.all(12),
          radius: 16,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _amThief
                      ? (_treasureRoom == null
                          ? 'Pick a secret treasure room'
                          : 'Treasure in room $_treasureRoom')
                      : 'Place 3 cameras (${_cameras.length}/3)',
                  style: TextStyle(fontSize: 12.5, color: palette.primaryText),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: palette.onAccentText,
                ),
                onPressed: readyToLock && !_setupLocked
                    ? () async {
                        if (_isSolo) {
                          if (_amThief) {
                            _cameras
                              ..clear()
                              ..addAll(HeistBot.chooseCameras(
                                plan: _plan,
                                difficulty: widget.soloDifficulty!,
                                rng: _soloRng,
                              ));
                          }
                          setState(() {
                            _setupDone = true;
                            _banner = _amThief
                                ? 'Infiltration begins! Sneak to the treasure and back.'
                                : 'Patrol begins! Intercept the thief before turn 15.';
                          });
                          return;
                        }
                        setState(() => _setupLocked = true);
                        await _rtdb.submitSecretAndLock(
                          matchId: widget.matchId,
                          turnKey: 'heist_setup_r$_round',
                          uid: widget.myUid,
                          secretPayload: {'ready': true},
                        );
                      }
                    : null,
                child: Text(_setupLocked ? 'Locked...' : 'Lock Setup'),
              ),
            ],
          ),
        ),
      );
    }

    if (_matchFinished) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: EditorialCard(
          padding: const EdgeInsets.all(14),
          radius: 18,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Final Score: $_totalScoreA – $_totalScoreB',
                style: TextStyle(fontFamily: 'serif', fontWeight: FontWeight.bold, color: palette.primaryText),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isSolo) ...[
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accentColor,
                        foregroundColor: palette.onAccentText,
                      ),
                      onPressed: _startSoloMatch,
                      child: const Text('Rematch'),
                    ),
                    const SizedBox(width: 8),
                  ] else ...[
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accentColor,
                        foregroundColor: palette.onAccentText,
                      ),
                      onPressed: () async {
                        final spaceId = context.read<AuthProvider>().space?.id ?? '';
                        try {
                          await _rtdb.openLobby(
                            gameId: 'heist',
                            hostUid: widget.myUid,
                            hostName: widget.myName,
                            spaceId: spaceId,
                          );
                        } catch (_) {}
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Sent Heist rematch invite to ${widget.partnerName}!')),
                          );
                        }
                      },
                      child: const Text('Challenge Again'),
                    ),
                    const SizedBox(width: 8),
                  ],
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Playroom'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: EditorialCard(
        padding: const EdgeInsets.all(10),
        radius: 16,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_amThief)
              Wrap(
                spacing: 8,
                children: [
                  if (_thiefRoom == _treasureRoom && !_hasTreasure)
                    ChoiceChip(
                      label: const Text('Grab 💰'),
                      selected: _pendingGrab,
                      onSelected: (v) => setState(() => _pendingGrab = v),
                    ),
                  ChoiceChip(
                    label: Text('Decoy ($_decoysLeft)'),
                    selected: _pendingTool == HeistTool.decoy,
                    onSelected: _decoysLeft > 0
                        ? (v) => setState(() => _pendingTool = v ? HeistTool.decoy : null)
                        : null,
                  ),
                  ChoiceChip(
                    label: Text('Hide ($_hidesLeft)'),
                    selected: _pendingTool == HeistTool.hide,
                    onSelected: _hidesLeft > 0
                        ? (v) => setState(() => _pendingTool = v ? HeistTool.hide : null)
                        : null,
                  ),
                  ChoiceChip(
                    label: Text('Dash ($_dashesLeft)'),
                    selected: _pendingTool == HeistTool.dash,
                    onSelected: _dashesLeft > 0
                        ? (v) => setState(() => _pendingTool = v ? HeistTool.dash : null)
                        : null,
                  ),
                ],
              )
            else
              Text(
                'Tap adjacent room to patrol · Tap 📷 to check · Long-press room for 📌',
                style: TextStyle(fontSize: 11, color: palette.secondaryText),
              ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.accentColor,
                  foregroundColor: palette.onAccentText,
                ),
                onPressed: _turnLocked
                    ? null
                    : () async {
                        if (_isSolo) {
                          _resolveSoloTurn();
                          return;
                        }
                        setState(() => _turnLocked = true);
                        final turnKey = 'heist_r${_round}_t$_turn';
                        if (_amThief) {
                          if (_pendingTool == HeistTool.decoy) _decoysLeft--;
                          if (_pendingTool == HeistTool.hide) _hidesLeft--;
                          if (_pendingTool == HeistTool.dash) _dashesLeft--;
                          await _rtdb.submitSecretAndLock(
                            matchId: widget.matchId,
                            turnKey: turnKey,
                            uid: widget.myUid,
                            secretPayload: {
                              'room': _pendingMoveRoom ?? _thiefRoom,
                              'grab': _pendingGrab,
                              'tool': _pendingTool?.name,
                              'decoyRoom': _pendingDecoyRoom,
                            },
                          );
                        } else {
                          if (_selectedCameraCheck != null) {
                            _cameras.remove(_selectedCameraCheck);
                          }
                          await _rtdb.submitSecretAndLock(
                            matchId: widget.matchId,
                            turnKey: turnKey,
                            uid: widget.myUid,
                            secretPayload: {
                              'patrol': _pendingMoveRoom ?? _patrolRoom,
                              'cam': _selectedCameraCheck,
                            },
                          );
                        }
                      },
                child: Text(_turnLocked ? 'Waiting for partner...' : 'Lock Action'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _resolveSoloTurn() {
    final diff = widget.soloDifficulty!;
    late final HeistThiefAction tAction;
    late final HeistGuardAction gAction;

    if (_amThief) {
      if (_pendingTool == HeistTool.decoy) _decoysLeft--;
      if (_pendingTool == HeistTool.hide) _hidesLeft--;
      if (_pendingTool == HeistTool.dash) _dashesLeft--;
      tAction = HeistThiefAction(
        targetRoom: _pendingMoveRoom ?? _thiefRoom,
        grabTreasure: _pendingGrab,
        tool: _pendingTool,
        decoyRoom: _pendingDecoyRoom,
      );
      gAction = HeistBot.chooseGuardAction(
        plan: _plan,
        patrolRoom: _patrolRoom,
        remainingCameras: _cameras,
        knownThiefRoom: _cameraAlertRoom,
        alarmQuarter: _alarmQuarter,
        turnNumber: _turn,
        difficulty: diff,
        rng: _soloRng,
      );
      if (gAction.cameraCheckRoom != null) {
        _cameras.remove(gAction.cameraCheckRoom);
      }
    } else {
      if (_selectedCameraCheck != null) {
        _cameras.remove(_selectedCameraCheck);
      }
      gAction = HeistGuardAction(
        patrolTargetRoom: _pendingMoveRoom ?? _patrolRoom,
        cameraCheckRoom: _selectedCameraCheck,
      );
      tAction = HeistBot.chooseThiefAction(
        plan: _plan,
        thiefRoom: _thiefRoom,
        patrolRoom: _patrolRoom,
        treasureRoom: _treasureRoom!,
        hasTreasure: _hasTreasure,
        decoysLeft: _decoysLeft,
        hidesLeft: _hidesLeft,
        dashesLeft: _dashesLeft,
        difficulty: diff,
        rng: _soloRng,
      );
      if (tAction.tool == HeistTool.decoy) _decoysLeft--;
      if (tAction.tool == HeistTool.hide) _hidesLeft--;
      if (tAction.tool == HeistTool.dash) _dashesLeft--;
    }

    final out = HeistEngine.resolveTurn(
      plan: _plan,
      turnNumber: _turn,
      currentPatrolRoom: _patrolRoom,
      currentThiefRoom: _thiefRoom,
      treasureRoom: _treasureRoom!,
      currentlyHasTreasure: _hasTreasure,
      activeCameras: _cameras,
      guardAction: gAction,
      thiefAction: tAction,
    );

    _patrolRoom = out.newPatrolRoom;
    _thiefRoom = out.newThiefRoom;
    _hasTreasure = out.hasTreasure;
    _cameraAlertRoom = out.cameraAlertRoom;
    if (out.alarmQuarter != null) _alarmQuarter = out.alarmQuarter;
    _pendingMoveRoom = null;
    _pendingGrab = false;
    _pendingTool = null;
    _pendingDecoyRoom = null;
    _selectedCameraCheck = null;

    if (out.roundWinnerRole != null) {
      final thiefWins = out.roundWinnerRole == 'thief';
      final pts = HeistEngine.roundPointsForWinner(
        turnNumber: _turn,
        turnLimitReached: out.turnLimitReached,
      );
      if (thiefWins == _amThief) {
        _totalScoreA += pts;
      } else {
        _totalScoreB += pts;
      }
      final isFinalRound =
          (_round >= HeistConstants.baseRounds && _totalScoreA != _totalScoreB) || _round >= 5;
      if (isFinalRound) {
        _matchFinished = true;
        final won = _totalScoreA == _totalScoreB ? null : (_totalScoreA > _totalScoreB);
        unawaited(SoloStatsService.recordMatch(
          gameId: 'heist',
          difficulty: diff,
          won: won,
          score: _totalScoreA,
        ));
        _banner = 'Match complete! Final score: $_totalScoreA – $_totalScoreB';
      } else {
        _round++;
        _resetSoloRoundState();
        _banner =
            '${thiefWins ? "Thief escaped!" : "Guard caught the thief!"} (+$pts pts) · Starting Round $_round';
      }
      setState(() {});
      return;
    }

    _turn++;
    if (out.cameraHit) {
      _triggerHeistFx(out.newThiefRoom, const Color(0xFFEF4444), PlayroomChime.alarm);
      _banner = 'Camera pinged Thief in Room ${out.newThiefRoom}!';
    } else if (out.alarmQuarter != null) {
      _triggerHeistFx(out.newThiefRoom, const Color(0xFFD97706), PlayroomChime.combo);
      _banner = 'Treasure grabbed! Quadrant ${out.alarmQuarter! + 1} alarm active!';
    } else if (out.echoTriggered) {
      _triggerHeistFx(out.newThiefRoom, const Color(0xFFF59E0B), PlayroomChime.alarm);
      _banner = 'Echo Corridor! Footsteps echoed in the middle hall.';
    } else {
      unawaited(PlayroomAudioFx.play(PlayroomChime.flip));
      _banner = 'Turn $_turn/15 · Choose your next move.';
    }
    setState(() {});
  }

  void _triggerHeistFx(int room, Color color, PlayroomChime chime) {
    unawaited(PlayroomAudioFx.play(chime));
    final r = room ~/ HeistConstants.gridSize;
    final c = room % HeistConstants.gridSize;
    _burstCenter = Offset((c + 0.5) / HeistConstants.gridSize, (r + 0.5) / HeistConstants.gridSize);
    _burstColor = color;
    _burstKey++;
  }
}

enum _HeistIconKind { thief, guard, treasure, camera }

class _HeistVectorIcon extends StatelessWidget {
  final _HeistIconKind kind;
  final Color color;
  final double size;

  const _HeistVectorIcon({
    required this.kind,
    required this.color,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    final icon = switch (kind) {
      _HeistIconKind.thief => Icons.masks_rounded,
      _HeistIconKind.guard => Icons.flashlight_on_rounded,
      _HeistIconKind.treasure => Icons.diamond_rounded,
      _HeistIconKind.camera => Icons.videocam_rounded,
    };
    return Icon(icon, size: size, color: color);
  }
}
