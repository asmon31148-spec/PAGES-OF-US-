import 'dart:async';
import 'dart:math' as math;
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

class TerritoryGridScreen extends StatefulWidget {
  final String matchId;
  final String myUid;
  final String myName;
  final String partnerUid;
  final String partnerName;
  final bool startInTutorial;
  final BotDifficulty? soloDifficulty;

  const TerritoryGridScreen({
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
  State<TerritoryGridScreen> createState() => _TerritoryGridScreenState();
}

class _TerritoryGridScreenState extends State<TerritoryGridScreen> {
  final _rtdb = PlayroomRtdbService.instance;

  TerritoryGameState? _state;
  Map<String, dynamic>? _meta;
  StreamSubscription? _metaSub;
  StreamSubscription? _movesSub;
  StreamSubscription? _locksSub;
  StreamSubscription? _partnerPresSub;
  Timer? _tickTimer;
  Timer? _botTimer;

  TerritorySpecialMove? _selectedSpecial;
  List<int> _spyHighlights = const [];
  Set<int> _recentFlipped = const {};
  Set<int> _recentBombed = const {};
  int? _lastMoveCell;
  String? _statusBanner;

  // Move preview state (tap once to preview directional captures/bomb; tap again or Confirm)
  int? _previewCell;
  Set<int> _previewFlips = const {};
  Set<int> _previewBombs = const {};
  int _previewDelta = 0;

  // Solo state
  bool _soloPaused = false;
  bool _showScoreBreakdown = false;
  late SeededRng _soloRng;
  BotProfile? _botProfile;

  // FX state
  int _burstKey = 0;
  Offset _burstCenter = const Offset(0.5, 0.5);
  Color? _burstColor;

  int? _myOpeningPick;
  bool _openingLocked = false;
  bool _resolvingOpening = false;
  bool _recordedResult = false;
  bool _submittingMove = false;

  // Interactive tutorial mode
  bool _inTutorial = false;
  int _tutorialStep = 0;
  late TerritoryGameState _tutorialState;

  bool get _isSolo => widget.soloDifficulty != null;

  @override
  void initState() {
    super.initState();
    unawaited(SoloStatsService.ensureLoaded());
    if (widget.startInTutorial || widget.matchId == 'tutorial') {
      _startTutorial();
    } else if (_isSolo) {
      _startSoloMatch();
    } else {
      _checkFirstTimeTutorialAndBind();
    }
    _tickTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted || _inTutorial || _isSolo) return;
      _checkTimerExpiryAndPause();
      setState(() {});
    });
  }

  void _startSoloMatch({int? customSeed}) {
    _botTimer?.cancel();
    final diff = widget.soloDifficulty ?? BotDifficulty.medium;
    _botProfile = BotProfile.forGame(gameId: 'territory_grid', difficulty: diff);
    final seed = customSeed ?? DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;
    _soloRng = SeededRng(seed);
    _state = TerritoryGameState.initial(
      playerA: widget.myUid,
      playerB: _botProfile!.id,
      seed: seed,
    );
    _myOpeningPick = null;
    _openingLocked = false;
    _recordedResult = false;
    _soloPaused = false;
    _selectedSpecial = null;
    _spyHighlights = const [];
    _recentFlipped = const {};
    _recentBombed = const {};
    _lastMoveCell = null;
    _clearPreview();
    _statusBanner = 'Pick any starting cell on the 7×7 board!';
    if (mounted) setState(() {});
  }

  void _clearPreview() {
    _previewCell = null;
    _previewFlips = const {};
    _previewBombs = const {};
    _previewDelta = 0;
  }

  Future<void> _checkFirstTimeTutorialAndBind() async {
    _bindLiveMatch();
    final tutSub = _rtdb.streamTutorialStatus(widget.myUid).first;
    final done = (await tutSub)['territory_grid'] == true;
    if (!done && mounted && (_meta?['moveNumber'] as num?)?.toInt() == 0) {
      // Ready for live match
    }
  }

  void _startTutorial() {
    _tutorialState = TerritoryGameState.initial(
      playerA: widget.myUid,
      playerB: 'bot',
      seed: 123,
    ).resolveOpening(pickA: 10, pickB: 38);
    _clearPreview();
    setState(() {
      _inTutorial = true;
      _tutorialStep = 0;
      _spyHighlights = const [];
      _selectedSpecial = null;
      _statusBanner = 'Step 1: Tap any glowing empty cell to claim it!';
    });
  }

  void _bindLiveMatch() {
    _metaSub = _rtdb.streamMatchMeta(widget.matchId).listen((meta) {
      if (!mounted || meta == null) return;
      _meta = meta;
      if (_state == null) {
        final pA = meta['playerA']?.toString() ?? widget.myUid;
        final pB = meta['playerB']?.toString() ?? widget.partnerUid;
        final seed = (meta['seed'] as num?)?.toInt() ?? 1;
        _state = TerritoryGameState.initial(playerA: pA, playerB: pB, seed: seed);
      }
      setState(() {});
    });

    _locksSub = _rtdb.streamLocks(widget.matchId, 'opening').listen((locks) async {
      if (!mounted || _state == null || _state!.phase != TerritoryPhase.opening) return;
      if (_resolvingOpening) return;
      final pA = _state!.playerA;
      final pB = _state!.playerB;
      if (locks[pA] == true && locks[pB] == true) {
        _resolvingOpening = true;
        final secA = await _rtdb.readSecret(matchId: widget.matchId, uid: pA, turnKey: 'opening');
        final secB = await _rtdb.readSecret(matchId: widget.matchId, uid: pB, turnKey: 'opening');
        final pickA = (secA?['cell'] as num?)?.toInt();
        final pickB = (secB?['cell'] as num?)?.toInt();
        if (pickA != null && pickB != null && _state != null) {
          final resolved = _state!.resolveOpening(pickA: pickA, pickB: pickB);
          if (resolved.phase == TerritoryPhase.playing) {
            _state = resolved;
            if (widget.myUid == pA) {
              await _rtdb.updateMatchMeta(widget.matchId, {
                'currentTurnUid': resolved.currentTurnUid,
                'turnDeadlineMs': _rtdb.serverNowMs +
                    TerritoryConstants.moveTimerSeconds * 1000,
                'openingPickA': pickA,
                'openingPickB': pickB,
              });
            }
          } else {
            _myOpeningPick = null;
            _openingLocked = false;
            _statusBanner = 'Same cell picked! Pick another starting cell.';
          }
        }
        _resolvingOpening = false;
        if (mounted) setState(() {});
      }
    });

    _movesSub = _rtdb.streamMatchMoves(widget.matchId).listen((moves) {
      if (!mounted || _meta == null) return;
      _rebuildStateFromLog(moves);
    });

    _partnerPresSub = _rtdb.streamPresence(widget.partnerUid).listen((pres) {
      if (!mounted || _meta == null) return;
      final serverNow = _rtdb.serverNowMs;
      final awayMs = serverNow - pres.heartbeatAtMs;
      final isPaused = _meta?['paused'] == true;
      if (_meta?['status'] == 'playing' &&
          !pres.isLiveInPlayroom(serverNow) &&
          awayMs > 15000 &&
          !isPaused) {
        _rtdb.pauseMatch(widget.matchId, widget.partnerUid);
      } else if (isPaused &&
          _meta?['pausedBy'] == widget.partnerUid &&
          pres.isLiveInPlayroom(serverNow)) {
        _rtdb.resumeMatch(widget.matchId);
      }
    });
  }

  void _rebuildStateFromLog(Map<int, Map<String, dynamic>> moves) {
    final meta = _meta;
    if (meta == null) return;
    final pA = meta['playerA']?.toString() ?? widget.myUid;
    final pB = meta['playerB']?.toString() ?? widget.partnerUid;
    final seed = (meta['seed'] as num?)?.toInt() ?? 1;
    var g = TerritoryGameState.initial(playerA: pA, playerB: pB, seed: seed);

    final pickA = (meta['openingPickA'] as num?)?.toInt();
    final pickB = (meta['openingPickB'] as num?)?.toInt();
    if (pickA != null && pickB != null) {
      g = g.resolveOpening(pickA: pickA, pickB: pickB);
    }

    final sortedKeys = moves.keys.toList()..sort();
    TerritoryMoveResult? lastRes;
    int? lastTarget;
    for (final k in sortedKeys) {
      if (g.phase != TerritoryPhase.playing) break;
      final m = moves[k]!;
      final uid = m['uid']?.toString() ?? '';
      final isTimeout = m['isTimeout'] == true;
      final target = (m['targetIndex'] as num?)?.toInt();
      final spName = m['special']?.toString();
      TerritorySpecialMove? sp;
      if (spName != null) {
        sp = TerritorySpecialMove.values
            .cast<TerritorySpecialMove?>()
            .firstWhere((e) => e?.name == spName, orElse: () => null);
      }
      if (uid == g.currentTurnUid) {
        lastRes = g.applyMove(
          uid: uid,
          targetIndex: target,
          special: sp,
          isTimeout: isTimeout,
        );
        g = lastRes.state;
        lastTarget = target;
      }
    }

    _state = g;
    if (lastRes != null) {
      _recentFlipped = lastRes.flippedCells.toSet();
      _recentBombed = lastRes.bombedCells.toSet();
      _lastMoveCell = lastTarget;
      _clearPreview();
      if (lastRes.triggeredCombo) {
        _statusBanner = 'Combo! 3 encirclements in a row (+3 pts)';
        _triggerBoardFx(lastTarget, const Color(0xFFF59E0B), PlayroomChime.combo);
      } else if (lastRes.flippedCells.isNotEmpty) {
        _statusBanner = 'Flipped ${lastRes.flippedCells.length} cell${lastRes.flippedCells.length == 1 ? '' : 's'}!';
        _triggerBoardFx(lastTarget, null, PlayroomChime.flip);
      } else if (lastRes.bombedCells.isNotEmpty) {
        _triggerBoardFx(lastTarget, const Color(0xFFEF4444), PlayroomChime.alarm);
      }
    }
    if (g.phase == TerritoryPhase.finished && !_recordedResult) {
      _recordedResult = true;
      unawaited(_rtdb.recordMatchResult(
        matchId: widget.matchId,
        gameId: 'territory_grid',
        playerA: pA,
        playerB: pB,
        winnerUid: g.winnerUid,
        leaguePointsByUid: g.leaguePointsEarned(),
        summary: {
          'scoreA': g.scoreFor(pA).total,
          'scoreB': g.scoreFor(pB).total,
        },
      ));
      unawaited(_rtdb.cancelLobby('territory_grid'));
    }
    setState(() {});
  }

  void _checkTimerExpiryAndPause() {
    final meta = _meta;
    final g = _state;
    if (meta == null || g == null) return;
    if (g.phase != TerritoryPhase.playing) return;
    if (meta['paused'] == true) {
      final pausedAt = (meta['pausedAtMs'] as num?)?.toInt() ?? 0;
      if (pausedAt > 0 && (_rtdb.serverNowMs - pausedAt) > 5 * 60 * 1000) {
        unawaited(_rtdb.abandonMatch(widget.matchId));
      }
      return;
    }
    final deadline = (meta['turnDeadlineMs'] as num?)?.toInt();
    if (deadline == null || _submittingMove) return;
    if (_rtdb.serverNowMs > deadline + 600) {
      final turnUid = g.currentTurnUid;
      if (turnUid != null && turnUid != widget.myUid) {
        _submitMove(uid: turnUid, isTimeout: true);
      }
    }
  }

  Future<void> _submitMove({
    required String uid,
    int? targetIndex,
    TerritorySpecialMove? special,
    bool isTimeout = false,
  }) async {
    final g = _state;
    if (g == null || _submittingMove) return;
    _submittingMove = true;
    try {
      final res = g.applyMove(
        uid: uid,
        targetIndex: targetIndex,
        special: special,
        isTimeout: isTimeout,
      );
      if (special == TerritorySpecialMove.spy) {
        setState(() {
          _state = res.state;
          _spyHighlights = res.spyHighlights;
          _selectedSpecial = null;
          _clearPreview();
          _statusBanner = 'Spy reveals 3 high-value cells (#1, #2, #3) for your opponent!';
        });
        return;
      }

      if (_isSolo) {
        _applySoloResult(res, targetIndex);
        return;
      }

      await _rtdb.submitTerritoryMoveTransaction(
        matchId: widget.matchId,
        expectedMoveNumber: (_meta?['moveNumber'] as num?)?.toInt() ?? 0,
        expectedTurnUid: uid,
        nextTurnUid: res.state.currentTurnUid ?? '',
        nextTurnSeconds: res.state.activeTurnSeconds,
        finishMatch: res.state.phase == TerritoryPhase.finished,
        movePayload: {
          'uid': uid,
          'targetIndex': targetIndex,
          'special': special?.name,
          'isTimeout': isTimeout,
        },
      );
      _selectedSpecial = null;
      _spyHighlights = const [];
      _clearPreview();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e'), duration: const Duration(seconds: 1)),
        );
      }
    } finally {
      _submittingMove = false;
    }
  }

  void _triggerBoardFx(int? cellIdx, Color? color, PlayroomChime chime) {
    unawaited(PlayroomAudioFx.play(chime));
    if (cellIdx != null && cellIdx >= 0 && cellIdx < TerritoryConstants.cellCount) {
      final r = cellIdx ~/ TerritoryConstants.boardSize;
      final c = cellIdx % TerritoryConstants.boardSize;
      _burstCenter = Offset((c + 0.5) / TerritoryConstants.boardSize, (r + 0.5) / TerritoryConstants.boardSize);
    } else {
      _burstCenter = const Offset(0.5, 0.5);
    }
    _burstColor = color;
    _burstKey++;
  }

  void _applySoloResult(TerritoryMoveResult res, int? targetIndex) {
    _state = res.state;
    _recentFlipped = res.flippedCells.toSet();
    _recentBombed = res.bombedCells.toSet();
    _lastMoveCell = targetIndex;
    _selectedSpecial = null;
    _spyHighlights = const [];
    _clearPreview();

    if (res.triggeredCombo) {
      _statusBanner = 'Combo! 3 encirclements in a row (+3 pts)';
      _triggerBoardFx(targetIndex, const Color(0xFFF59E0B), PlayroomChime.combo);
    } else if (res.flippedCells.isNotEmpty) {
      _statusBanner = 'Captured ${res.flippedCells.length} cell${res.flippedCells.length == 1 ? '' : 's'}!';
      _triggerBoardFx(targetIndex, null, PlayroomChime.flip);
    } else if (res.bombedCells.isNotEmpty) {
      _statusBanner = 'Bomb cleared ${res.bombedCells.length} cell${res.bombedCells.length == 1 ? '' : 's'}!';
      _triggerBoardFx(targetIndex, const Color(0xFFEF4444), PlayroomChime.alarm);
    } else {
      _statusBanner = null;
    }

    if (res.state.phase == TerritoryPhase.finished && !_recordedResult) {
      _recordedResult = true;
      final w = res.state.winnerUid;
      final bool? won = w == null ? null : (w == widget.myUid);
      unawaited(SoloStatsService.recordMatch(
        gameId: 'territory_grid',
        difficulty: widget.soloDifficulty!,
        won: won,
        score: res.state.scoreFor(widget.myUid).total,
      ));
      setState(() {});
      return;
    }

    setState(() {});
    _scheduleBotTurnIfNeeded();
  }

  void _scheduleBotTurnIfNeeded() {
    if (!_isSolo || _soloPaused) return;
    final g = _state;
    final botId = _botProfile?.id;
    if (g == null || botId == null) return;
    if (g.phase != TerritoryPhase.playing || g.currentTurnUid != botId) return;

    _botTimer?.cancel();
    final delayMs = SoloStatsService.reducedMotion.value ? 180 : 420;
    _botTimer = Timer(Duration(milliseconds: delayMs), () {
      if (!mounted || _soloPaused || _state == null) return;
      final current = _state!;
      if (current.phase != TerritoryPhase.playing || current.currentTurnUid != botId) {
        return;
      }
      final action = TerritoryGridBot.chooseAction(
        state: current,
        botUid: botId,
        difficulty: widget.soloDifficulty!,
        rng: _soloRng,
      );
      final res = current.applyMove(
        uid: botId,
        targetIndex: action.targetIndex,
        special: action.special,
      );
      _applySoloResult(res, action.targetIndex);
    });
  }

  @override
  void dispose() {
    _tickTimer?.cancel();
    _botTimer?.cancel();
    _metaSub?.cancel();
    _movesSub?.cancel();
    _locksSub?.cancel();
    _partnerPresSub?.cancel();
    super.dispose();
  }

  String _stampForUid(String uid) {
    if (_isSolo && uid == _botProfile?.id) return '🤖';
    final lower = (uid == widget.myUid ? widget.myName : widget.partnerName).toLowerCase();
    if (lower.contains('zubi') || lower.contains('zooob')) return '🐾';
    if (lower.contains('asmon')) return '🌙';
    return uid == (_state?.playerA ?? widget.myUid) ? '🌙' : '🐾';
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;

    final g = _inTutorial ? _tutorialState : _state;

    return PopScope(
      canPop: !_isSolo || g?.phase == TerritoryPhase.finished,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || !_isSolo) return;
        final leave = await _confirmLeaveSolo(palette, isDark);
        if (leave && mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SharedLivingThemeBackground(
          child: SafeArea(
            child: g == null
                ? Center(
                    child: CircularProgressIndicator(color: palette.accentColor),
                  )
                : Stack(
                    children: [
                      Column(
                        children: [
                          _buildTopBar(g, palette, isDark),
                          if (_isSolo && _botProfile != null)
                            _buildBotIdentityStrip(palette, isDark),
                          if (_showScoreBreakdown)
                            _buildScoreBreakdownStrip(g, palette, isDark),
                          if (_statusBanner != null)
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
                              child: EditorialCard(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                radius: 12,
                                child: Text(
                                  _statusBanner!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: palette.primaryText,
                                  ),
                                ),
                              ),
                            ),
                          _buildSprintBanner(g, palette),
                          if (_previewCell != null)
                            _buildPreviewConfirmBar(g, palette, isDark),
                          Expanded(
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: AspectRatio(
                                  aspectRatio: 1,
                                  child: _buildBoard(g, palette, isDark),
                                ),
                              ),
                            ),
                          ),
                          if (g.phase == TerritoryPhase.finished && !_inTutorial)
                            _buildResultCard(g, palette, isDark)
                          else
                            _buildBottomBar(g, palette, isDark),
                        ],
                      ),
                      if (_meta?['paused'] == true && !_inTutorial && !_isSolo)
                        _buildPausedOverlay(palette, isDark),
                      if (_soloPaused && _isSolo)
                        _buildSoloPauseOverlay(palette, isDark),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmLeaveSolo(ThemePalette palette, bool isDark) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: palette.cardBackground,
        title: Text('Leave Solo Match?', style: TextStyle(color: palette.primaryText)),
        content: Text(
          'Your current local practice board will be discarded.',
          style: TextStyle(color: palette.secondaryText),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Stay', style: TextStyle(color: palette.secondaryText)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: palette.accentColor,
              foregroundColor: palette.onAccentText,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return res ?? false;
  }

  Widget _buildBotIdentityStrip(ThemePalette palette, bool isDark) {
    final bot = _botProfile!;
    return Padding(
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
                '${bot.name} · ${bot.tagline}',
                style: TextStyle(fontSize: 11, color: palette.secondaryText),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            GestureDetector(
              onTap: () {
                setState(() => _soloPaused = !_soloPaused);
              },
              child: Icon(
                _soloPaused ? Icons.play_arrow_rounded : Icons.pause_rounded,
                size: 18,
                color: palette.primaryText,
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => _startSoloMatch(),
              child: Icon(Icons.refresh_rounded, size: 17, color: palette.primaryText),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreBreakdownStrip(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final myBd = g.scoreFor(widget.myUid);
    final oppId = _isSolo ? (_botProfile?.id ?? widget.partnerUid) : widget.partnerUid;
    final oppBd = g.scoreFor(oppId);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: palette.flatSurfaceColor(isDark),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: palette.crispBorderColor(isDark)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'You: ${myBd.baseCells}c + ${myBd.treasureBonus}★ + ${myBd.sprintBonus}⚡ + ${myBd.comboBonus}🔥',
              style: TextStyle(fontSize: 10.5, color: palette.primaryText, fontWeight: FontWeight.w600),
            ),
            Text(
              'Opp: ${oppBd.baseCells}c + ${oppBd.treasureBonus}★ + ${oppBd.sprintBonus}⚡ + ${oppBd.comboBonus}🔥',
              style: TextStyle(fontSize: 10.5, color: palette.secondaryText, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSprintBanner(TerritoryGameState g, ThemePalette palette) {
    if (g.phase != TerritoryPhase.playing) return const SizedBox.shrink();
    if (g.isSprintActive) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: palette.accentColor.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(99),
          ),
          child: Text(
            '⚡ FINAL SPRINT · 2× POINTS · ${_isSolo ? 'NO TIMER' : '5s TIMER'}',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: palette.accentColor,
              letterSpacing: 0.6,
            ),
          ),
        ),
      );
    }
    final toSprint = g.emptyCount - TerritoryConstants.sprintTriggerEmptyCells;
    if (toSprint > 0 && toSprint <= 3) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          '⚡ Sprint (2× pts) starts in $toSprint empty cell${toSprint == 1 ? '' : 's'}',
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w700,
            color: const Color(0xFFF59E0B),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  Widget _buildPreviewConfirmBar(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final isBomb = _selectedSpecial == TerritorySpecialMove.bomb;
    final label = isBomb
        ? 'Bomb hits ${_previewBombs.length} cell${_previewBombs.length == 1 ? '' : 's'}'
        : _previewFlips.isNotEmpty
            ? 'Flips ${_previewFlips.length} · +$_previewDelta pts'
            : '+$_previewDelta pt${_previewDelta == 1 ? '' : 's'}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: palette.cardBackground,
              borderRadius: BorderRadius.circular(99),
              border: Border.all(color: palette.accentColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => _confirmPreview(g),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: palette.accentColor,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: Text(
                      'Confirm',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: palette.onAccentText,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => setState(_clearPreview),
                  child: Icon(Icons.close_rounded, size: 16, color: palette.secondaryText),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopBar(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final scoreMe = g.scoreFor(widget.myUid).total;
    final partnerOrBot = _inTutorial
        ? 'bot'
        : (_isSolo ? (_botProfile?.id ?? 'bot') : widget.partnerUid);
    final oppLabel = _inTutorial
        ? 'Bot'
        : (_isSolo ? 'Bot' : widget.partnerName);
    final scorePartner = g.scoreFor(partnerOrBot).total;
    final myTurn = g.currentTurnUid == widget.myUid;

    final deadline = (_meta?['turnDeadlineMs'] as num?)?.toInt();
    final totalSecs = g.activeTurnSeconds;
    final remSecs = _inTutorial || _isSolo || deadline == null
        ? totalSecs
        : ((deadline - _rtdb.serverNowMs) / 1000).ceil().clamp(0, totalSecs);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 18),
            onPressed: () async {
              if (_isSolo && g.phase != TerritoryPhase.finished) {
                final leave = await _confirmLeaveSolo(palette, isDark);
                if (leave && mounted) Navigator.pop(context);
              } else {
                Navigator.pop(context);
              }
            },
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _showScoreBreakdown = !_showScoreBreakdown),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.cardBackground,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: myTurn ? palette.accentColor : palette.crispBorderColor(isDark),
                    width: myTurn ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${_stampForUid(widget.myUid)} ${widget.myName}: $scoreMe',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: palette.primaryText,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: palette.accentColor.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        g.phase == TerritoryPhase.opening
                            ? 'PICK'
                            : (_isSolo ? (myTurn ? 'YOUR TURN' : 'BOT...') : '${remSecs}s'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: palette.accentColor,
                        ),
                      ),
                    ),
                    Text(
                      '$oppLabel: $scorePartner ${_stampForUid(partnerOrBot)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 12.5,
                        color: palette.primaryText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.help_outline_rounded, color: palette.primaryText, size: 20),
            onPressed: () => PlayroomRulesSheet.show(
              context,
              gameId: 'territory_grid',
              onStartTutorial: _startTutorial,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final reducedMotion = SoloStatsService.reducedMotion.value ||
        SoloStatsService.graphicsQuality.value == PlayroomGraphicsQuality.batterySaver;
    final animDur = Duration(milliseconds: reducedMotion ? 80 : 220);

    return EditorialCard(
      padding: const EdgeInsets.all(8),
      radius: 20,
      child: Stack(
        children: [
          RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: _TerritoryGridLinesPainter(
                gridColor: palette.crispBorderColor(isDark).withValues(alpha: 0.45),
              ),
            ),
          ),
          GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: TerritoryConstants.boardSize,
              crossAxisSpacing: 4,
              mainAxisSpacing: 4,
            ),
            itemCount: TerritoryConstants.cellCount,
            itemBuilder: (context, idx) {
              final cell = g.board[idx];
              final isMine = cell.ownerUid == widget.myUid;
              final spyRank = _spyHighlights.indexOf(idx);
              final isSpy = spyRank >= 0;
              final isFlipped = _recentFlipped.contains(idx);
              final isBombed = _recentBombed.contains(idx);
              final isOpeningSelected = _myOpeningPick == idx;
              final isPreviewCenter = _previewCell == idx;
              final isPreviewFlip = _previewFlips.contains(idx);
              final isPreviewBomb = _previewBombs.contains(idx);
              final isLastMove = _lastMoveCell == idx;

              Gradient? tileGrad;
              Color tileBg = palette.subtleFillColor(isDark);
              if (!cell.isEmpty) {
                if (isMine) {
                  tileGrad = LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      palette.accentColor.withValues(alpha: 0.42),
                      palette.accentColor.withValues(alpha: 0.22),
                    ],
                  );
                } else {
                  tileGrad = LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF64748B).withValues(alpha: isDark ? 0.42 : 0.28),
                      const Color(0xFF475569).withValues(alpha: isDark ? 0.24 : 0.16),
                    ],
                  );
                }
              } else if (isOpeningSelected || isPreviewCenter) {
                tileBg = palette.accentColor.withValues(alpha: 0.26);
              } else if (isPreviewFlip) {
                tileBg = palette.accentColor.withValues(alpha: 0.14);
              }

              final borderColor = isPreviewCenter
                  ? palette.accentColor
                  : isPreviewFlip
                      ? palette.accentColor.withValues(alpha: 0.85)
                      : isPreviewBomb
                          ? const Color(0xFFEF4444)
                          : cell.isShielded
                              ? const Color(0xFF38BDF8)
                              : isSpy
                                  ? const Color(0xFFF59E0B)
                                  : isFlipped
                                      ? palette.accentColor
                                      : isBombed
                                          ? const Color(0xFFEF4444).withValues(alpha: 0.7)
                                          : palette.crispBorderColor(isDark);

              final borderWidth = (isPreviewCenter || isSpy || cell.isShielded) ? 2.0 : 1.0;

              return GestureDetector(
                onTap: () => _onCellTap(g, idx),
                child: TweenAnimationBuilder<double>(
                  key: ValueKey('cell_${idx}_${cell.ownerUid ?? 'e'}_$isFlipped'),
                  tween: Tween<double>(
                    begin: (!reducedMotion && (isFlipped || isLastMove)) ? 0.0 : 1.0,
                    end: 1.0,
                  ),
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutBack,
                  builder: (_, val, child) {
                    if (reducedMotion || (!isFlipped && !isLastMove)) return child!;
                    final angle = (1.0 - val) * (isFlipped ? 1.57 : 0.45);
                    final scale = isLastMove ? (0.86 + 0.14 * val) : 1.0;
                    return Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0015)
                        ..rotateY(angle)
                        ..scale(scale),
                      child: child,
                    );
                  },
                  child: AnimatedContainer(
                    duration: animDur,
                    decoration: BoxDecoration(
                      color: tileGrad == null ? tileBg : null,
                      gradient: tileGrad,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: borderColor, width: borderWidth),
                      boxShadow: isPreviewCenter && !reducedMotion
                          ? [
                              BoxShadow(
                                color: palette.accentColor.withValues(alpha: 0.35),
                                blurRadius: 8,
                              ),
                            ]
                          : (!cell.isEmpty && !reducedMotion)
                              ? [
                                  BoxShadow(
                                    color: (cell.ownerUid == widget.myUid
                                            ? palette.accentColor
                                            : const Color(0xFF38BDF8))
                                        .withValues(alpha: 0.16),
                                    blurRadius: 4,
                                  ),
                                ]
                              : null,
                    ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      if (cell.isTreasure && cell.isEmpty)
                        const Text('★', style: TextStyle(fontSize: 15, color: Color(0xFFD97706))),
                      if (!cell.isEmpty)
                        Text(
                          _stampForUid(cell.ownerUid!),
                          style: const TextStyle(fontSize: 16),
                        ),
                      if (cell.isTreasure && !cell.isEmpty)
                        const Positioned(
                          right: 2,
                          top: 1,
                          child: Text('★', style: TextStyle(fontSize: 9, color: Color(0xFFD97706))),
                        ),
                      if (cell.isShielded)
                        const Positioned(
                          left: 2,
                          bottom: 1,
                          child: Text('🛡️', style: TextStyle(fontSize: 9)),
                        ),
                      if (cell.claimedInSprint && !cell.isEmpty)
                        Positioned(
                          left: 2,
                          top: 2,
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: const BoxDecoration(
                              color: Color(0xFFF59E0B),
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      if (isLastMove && !cell.isEmpty)
                        Positioned(
                          right: 2,
                          bottom: 2,
                          child: Container(
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                              color: palette.accentColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                      if (isSpy && cell.isEmpty)
                        Positioned(
                          top: 1,
                          right: 2,
                          child: Text(
                            '#${spyRank + 1}',
                            style: const TextStyle(
                              fontSize: 8.5,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ),
                      if (isPreviewFlip)
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: palette.accentColor.withValues(alpha: 0.75),
                            shape: BoxShape.circle,
                          ),
                        ),
                    ],
                  ),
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

  void _onCellTap(TerritoryGameState g, int idx) {
    HapticFeedback.selectionClick();
    SoloStatsService.playSfx();
    if (_inTutorial) {
      _handleTutorialTap(idx);
      return;
    }

    if (g.phase == TerritoryPhase.opening) {
      if (_openingLocked || !g.board[idx].isEmpty) return;
      if (_isSolo) {
        final diff = widget.soloDifficulty ?? BotDifficulty.medium;
        final botPick = TerritoryGridBot.chooseOpeningPick(
          state: g,
          difficulty: diff,
          rng: _soloRng,
        );
        var resolved = g.resolveOpening(pickA: idx, pickB: botPick);
        if (resolved.phase == TerritoryPhase.opening) {
          // Rare tie on opening cell — shift bot pick deterministically
          final fallback = (botPick + 1) % TerritoryConstants.cellCount;
          resolved = g.resolveOpening(pickA: idx, pickB: fallback);
        }
        setState(() {
          _state = resolved;
          _myOpeningPick = idx;
          _lastMoveCell = idx;
          _statusBanner = resolved.currentTurnUid == widget.myUid
              ? 'Opening resolved! Your turn first.'
              : 'Opening resolved! Bot goes first.';
        });
        _scheduleBotTurnIfNeeded();
        return;
      }

      setState(() {
        _myOpeningPick = idx;
        _openingLocked = true;
        _statusBanner = 'Opening cell locked! Waiting for ${widget.partnerName}...';
      });
      _rtdb.submitSecretAndLock(
        matchId: widget.matchId,
        turnKey: 'opening',
        uid: widget.myUid,
        secretPayload: {'cell': idx},
      );
      return;
    }

    if (g.phase != TerritoryPhase.playing || g.currentTurnUid != widget.myUid) return;

    if (_selectedSpecial == TerritorySpecialMove.shield) {
      if (g.board[idx].ownerUid != widget.myUid || g.board[idx].isShielded) return;
      _submitMove(
        uid: widget.myUid,
        targetIndex: idx,
        special: TerritorySpecialMove.shield,
      );
      return;
    }

    if (_selectedSpecial == TerritorySpecialMove.bomb) {
      if (_previewCell == idx) {
        _confirmPreview(g);
        return;
      }
      final targets = g.previewBombTargets(idx);
      setState(() {
        _previewCell = idx;
        _previewBombs = targets.toSet();
        _previewFlips = const {};
        _previewDelta = 0;
      });
      return;
    }

    if (!g.board[idx].isEmpty) return;
    if (_previewCell == idx) {
      _confirmPreview(g);
      return;
    }
    final preview = g.previewClaim(widget.myUid, idx);
    setState(() {
      _previewCell = idx;
      _previewFlips = preview.flippedCells.toSet();
      _previewBombs = const {};
      _previewDelta = preview.scoreDelta;
    });
  }

  void _confirmPreview(TerritoryGameState g) {
    final idx = _previewCell;
    if (idx == null) return;
    if (_selectedSpecial == TerritorySpecialMove.bomb) {
      _submitMove(
        uid: widget.myUid,
        targetIndex: idx,
        special: TerritorySpecialMove.bomb,
      );
      return;
    }
    _submitMove(uid: widget.myUid, targetIndex: idx);
  }

  void _handleTutorialTap(int idx) {
    if (!_tutorialState.board[idx].isEmpty &&
        _selectedSpecial != TerritorySpecialMove.shield &&
        _selectedSpecial != TerritorySpecialMove.bomb) {
      return;
    }
    final res = _tutorialState.applyMove(
      uid: widget.myUid,
      targetIndex: idx,
      special: _selectedSpecial,
    );
    _tutorialState = res.state;
    _selectedSpecial = null;
    if (_tutorialState.phase == TerritoryPhase.playing &&
        _tutorialState.currentTurnUid == 'bot') {
      final empties = _tutorialState.board
          .where((c) => c.isEmpty)
          .map((c) => c.index)
          .toList();
      if (empties.isNotEmpty) {
        _tutorialState = _tutorialState
            .applyMove(uid: 'bot', targetIndex: empties.first)
            .state;
      }
    }
    _tutorialStep++;
    if (_tutorialStep >= 4) {
      _rtdb.markTutorialCompleted(widget.myUid, 'territory_grid');
      setState(() {
        _inTutorial = false;
        _statusBanner = 'Tutorial complete! Ready for the real board.';
      });
      if (widget.matchId == 'tutorial') Navigator.pop(context);
      return;
    }
    const prompts = [
      'Step 2: Try enclosing a bot cell between two of yours to flip it!',
      'Step 3: Tap Shield, Bomb, or Spy below to test a special move!',
      'Step 4: Claim one more cell to finish the tutorial!',
    ];
    setState(() {
      _statusBanner = prompts[(_tutorialStep - 1).clamp(0, prompts.length - 1)];
    });
  }

  Widget _buildBottomBar(TerritoryGameState g, ThemePalette palette, bool isDark) {
    if (_inTutorial) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _specialButton(g, TerritorySpecialMove.shield, 'Shield', Icons.shield_outlined, palette, isDark),
            _specialButton(g, TerritorySpecialMove.bomb, 'Bomb', Icons.cloud_outlined, palette, isDark),
            _specialButton(g, TerritorySpecialMove.spy, 'Spy', Icons.visibility_outlined, palette, isDark),
            TextButton(
              onPressed: () {
                _rtdb.markTutorialCompleted(widget.myUid, 'territory_grid');
                if (widget.matchId == 'tutorial') {
                  Navigator.pop(context);
                } else {
                  setState(() => _inTutorial = false);
                }
              },
              child: Text('Skip', style: TextStyle(color: palette.accentColor, fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _specialButton(g, TerritorySpecialMove.shield, 'Shield', Icons.shield_outlined, palette, isDark),
          _specialButton(g, TerritorySpecialMove.bomb, 'Bomb', Icons.cloud_outlined, palette, isDark),
          _specialButton(g, TerritorySpecialMove.spy, 'Spy', Icons.visibility_outlined, palette, isDark),
        ],
      ),
    );
  }

  Widget _specialButton(
    TerritoryGameState g,
    TerritorySpecialMove move,
    String label,
    IconData icon,
    ThemePalette palette,
    bool isDark,
  ) {
    final avail = (g.remainingSpecials[widget.myUid] ?? const {}).contains(move);
    final selected = _selectedSpecial == move;
    final myTurn = g.phase == TerritoryPhase.playing && g.currentTurnUid == widget.myUid;

    return GestureDetector(
      onTap: avail && myTurn
          ? () {
              _clearPreview();
              if (move == TerritorySpecialMove.spy) {
                if (_inTutorial) {
                  setState(() {
                    _spyHighlights = _tutorialState.computeSpyTargets(widget.myUid);
                    _statusBanner = 'Spy highlighted 3 hot cells!';
                  });
                } else {
                  _submitMove(uid: widget.myUid, special: TerritorySpecialMove.spy);
                }
                return;
              }
              setState(() => _selectedSpecial = selected ? null : move);
            }
          : null,
      child: Opacity(
        opacity: avail ? 1.0 : 0.38,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            color: selected ? palette.accentColor : palette.cardBackground,
            borderRadius: BorderRadius.circular(99),
            border: Border.all(
              color: selected ? palette.accentColor : palette.crispBorderColor(isDark),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? palette.onAccentText : palette.primaryText,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: selected ? palette.onAccentText : palette.primaryText,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultCard(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final w = g.winnerUid;
    final iWon = w == widget.myUid;
    final headline = w == null
        ? 'A tie! Balanced minds.'
        : (iWon ? 'Victory on the grid!' : (_isSolo ? 'Bot took this board!' : 'My turn next time!'));
    final oppId = _isSolo ? (_botProfile?.id ?? widget.partnerUid) : widget.partnerUid;
    final oppName = _isSolo ? 'Bot' : widget.partnerName;
    final myBd = g.scoreFor(widget.myUid);
    final pBd = g.scoreFor(oppId);
    final league = g.leaguePointsEarned();

    final insight = myBd.treasureBonus < pBd.treasureBonus
        ? 'Insight: Securing 3× Treasure cells early swung the score.'
        : myBd.comboBonus > 0
            ? 'Insight: Your encirclement streak (+${myBd.comboBonus} pts) paid off!'
            : 'Insight: Guard edges and corners so your lines cannot be bracketed.';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: EditorialCard(
        padding: const EdgeInsets.all(14),
        radius: 18,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              headline,
              style: TextStyle(
                fontFamily: 'serif',
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: palette.primaryText,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _isSolo
                  ? '${widget.myName}: ${myBd.total} pts · $oppName: ${pBd.total} pts (Solo Practice)'
                  : '${widget.myName}: ${myBd.total} pts (+${league[widget.myUid] ?? 0} league) · '
                      '$oppName: ${pBd.total} pts (+${league[oppId] ?? 0} league)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.secondaryText),
            ),
            const SizedBox(height: 4),
            Text(
              insight,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: palette.accentColor, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_isSolo) ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.accentColor,
                      foregroundColor: palette.onAccentText,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text('Rematch'),
                    onPressed: () => _startSoloMatch(),
                  ),
                  const SizedBox(width: 10),
                ] else ...[
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.accentColor,
                      foregroundColor: palette.onAccentText,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text('Challenge Again'),
                    onPressed: () async {
                      final spaceId = context.read<AuthProvider>().space?.id ?? '';
                      try {
                        await _rtdb.openLobby(
                          gameId: 'territory_grid',
                          hostUid: widget.myUid,
                          hostName: widget.myName,
                          spaceId: spaceId,
                        );
                      } catch (_) {}
                      if (mounted) {
                        Navigator.pop(context);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Sent Territory Grid rematch invite to ${widget.partnerName}!')),
                        );
                      }
                    },
                  ),
                  const SizedBox(width: 10),
                ],
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: palette.primaryText,
                    side: BorderSide(color: palette.crispBorderColor(isDark)),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Back to Playroom'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSoloPauseOverlay(ThemePalette palette, bool isDark) {
    return Container(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EditorialCard(
            padding: const EdgeInsets.all(20),
            radius: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pause_circle_outline_rounded, size: 42, color: palette.accentColor),
                const SizedBox(height: 10),
                Text(
                  'Solo Match Paused',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: palette.accentColor,
                        foregroundColor: palette.onAccentText,
                      ),
                      onPressed: () {
                        setState(() => _soloPaused = false);
                        _scheduleBotTurnIfNeeded();
                      },
                      child: const Text('Resume'),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: () => _startSoloMatch(),
                      child: const Text('Restart'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPausedOverlay(ThemePalette palette, bool isDark) {
    return Container(
      color: Colors.black.withValues(alpha: 0.45),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: EditorialCard(
            padding: const EdgeInsets.all(20),
            radius: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.pause_circle_outline_rounded, size: 42, color: palette.accentColor),
                const SizedBox(height: 10),
                Text(
                  'Waiting for ${widget.partnerName}...',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: palette.primaryText,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Timer is frozen. Match resumes automatically when they return (auto-abandons after 5m).',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TerritoryGridLinesPainter extends CustomPainter {
  final Color gridColor;

  const _TerritoryGridLinesPainter({required this.gridColor});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor
      ..strokeWidth = 0.75
      ..style = PaintingStyle.stroke;

    const count = TerritoryConstants.boardSize;
    final cellW = size.width / count;
    final cellH = size.height / count;

    for (var i = 1; i < count; i++) {
      final x = cellW * i;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      final y = cellH * i;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Subtle center-crosshair accent around (3,3)
    final centerPaint = Paint()
      ..color = gridColor.withValues(alpha: math.min(1.0, gridColor.a * 1.4))
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final centerRect = Rect.fromLTWH(cellW * 3, cellH * 3, cellW, cellH);
    canvas.drawRRect(
      RRect.fromRectAndRadius(centerRect.deflate(1), const Radius.circular(6)),
      centerPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _TerritoryGridLinesPainter oldDelegate) =>
      oldDelegate.gridColor != gridColor;
}
