import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:games_core/games_core.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../services/playroom_rtdb_service.dart';

class TerritoryGridScreen extends StatefulWidget {
  final String matchId;
  final String myUid;
  final String myName;
  final String partnerUid;
  final String partnerName;
  final bool startInTutorial;

  const TerritoryGridScreen({
    super.key,
    required this.matchId,
    required this.myUid,
    required this.myName,
    required this.partnerUid,
    required this.partnerName,
    this.startInTutorial = false,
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

  TerritorySpecialMove? _selectedSpecial;
  List<int> _spyHighlights = const [];
  Set<int> _recentFlipped = const {};
  Set<int> _recentBombed = const {};
  String? _statusBanner;

  int? _myOpeningPick;
  bool _openingLocked = false;
  bool _resolvingOpening = false;
  bool _recordedResult = false;
  bool _submittingMove = false;

  // Interactive tutorial mode
  bool _inTutorial = false;
  int _tutorialStep = 0;
  late TerritoryGameState _tutorialState;

  @override
  void initState() {
    super.initState();
    if (widget.startInTutorial || widget.matchId == 'tutorial') {
      _startTutorial();
    } else {
      _checkFirstTimeTutorialAndBind();
    }
    _tickTimer = Timer.periodic(const Duration(milliseconds: 400), (_) {
      if (!mounted || _inTutorial) return;
      _checkTimerExpiryAndPause();
      setState(() {});
    });
  }

  Future<void> _checkFirstTimeTutorialAndBind() async {
    _bindLiveMatch();
    final tutSub = _rtdb.streamTutorialStatus(widget.myUid).first;
    final done = (await tutSub)['territory_grid'] == true;
    if (!done && mounted && (_meta?['moveNumber'] as num?)?.toInt() == 0) {
      // Offer or run tutorial if never completed
    }
  }

  void _startTutorial() {
    _tutorialState = TerritoryGameState.initial(
      playerA: widget.myUid,
      playerB: 'bot',
      seed: 123,
    ).resolveOpening(pickA: 10, pickB: 38);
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
            // Same cell picked -> reset opening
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
      }
    }

    _state = g;
    if (lastRes != null) {
      _recentFlipped = lastRes.flippedCells.toSet();
      _recentBombed = lastRes.bombedCells.toSet();
      if (lastRes.triggeredCombo) {
        _statusBanner = 'Combo! 3 encirclements in a row (+3 pts)';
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
      // Waiting player (or either player) submits atomic timeout move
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
          _statusBanner = 'Spy reveals 3 high-value cells for your opponent!';
        });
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

  @override
  void dispose() {
    _tickTimer?.cancel();
    _metaSub?.cancel();
    _movesSub?.cancel();
    _locksSub?.cancel();
    _partnerPresSub?.cancel();
    super.dispose();
  }

  String _stampForUid(String uid) {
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

    return Scaffold(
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
                        if (_statusBanner != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                            child: EditorialCard(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
                        if (g.isSprintActive && g.phase == TerritoryPhase.playing)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              '⚡ FINAL SPRINT · 2× POINTS · 5s TIMER',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: palette.accentColor,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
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
                    if (_meta?['paused'] == true && !_inTutorial)
                      _buildPausedOverlay(palette, isDark),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildTopBar(TerritoryGameState g, ThemePalette palette, bool isDark) {
    final scoreMe = g.scoreFor(widget.myUid).total;
    final partnerOrBot = _inTutorial ? 'bot' : widget.partnerUid;
    final scorePartner = g.scoreFor(partnerOrBot).total;
    final myTurn = g.currentTurnUid == widget.myUid;

    final deadline = (_meta?['turnDeadlineMs'] as num?)?.toInt();
    final totalSecs = g.activeTurnSeconds;
    final remSecs = _inTutorial || deadline == null
        ? totalSecs
        : ((deadline - _rtdb.serverNowMs) / 1000).ceil().clamp(0, totalSecs);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
      child: Row(
        children: [
          IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 18),
            onPressed: () => Navigator.pop(context),
          ),
          Expanded(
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
                          : '${remSecs}s',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: palette.accentColor,
                      ),
                    ),
                  ),
                  Text(
                    '${_inTutorial ? 'Bot' : widget.partnerName}: $scorePartner ${_stampForUid(partnerOrBot)}',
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
          IconButton(
            icon: Icon(Icons.help_outline_rounded, color: palette.primaryText, size: 20),
            onPressed: _startTutorial,
          ),
        ],
      ),
    );
  }

  Widget _buildBoard(TerritoryGameState g, ThemePalette palette, bool isDark) {
    return EditorialCard(
      padding: const EdgeInsets.all(8),
      radius: 20,
      child: GridView.builder(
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
          final isSpy = _spyHighlights.contains(idx);
          final isFlipped = _recentFlipped.contains(idx);
          final isBombed = _recentBombed.contains(idx);
          final isOpeningSelected = _myOpeningPick == idx;

          Color tileBg = palette.subtleFillColor(isDark);
          if (!cell.isEmpty) {
            tileBg = isMine
                ? palette.accentColor.withValues(alpha: 0.28)
                : palette.secondaryText.withValues(alpha: 0.22);
          } else if (isOpeningSelected) {
            tileBg = palette.accentColor.withValues(alpha: 0.24);
          }

          return GestureDetector(
            onTap: () => _onCellTap(g, idx),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              decoration: BoxDecoration(
                color: tileBg,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(
                  color: isSpy
                      ? const Color(0xFFF59E0B)
                      : isFlipped
                          ? palette.accentColor
                          : isBombed
                              ? palette.secondaryText
                              : palette.crispBorderColor(isDark),
                  width: isSpy ? 2.0 : 1.0,
                ),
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
                  if (isSpy && cell.isEmpty)
                    const Positioned(
                      top: 1,
                      right: 2,
                      child: Text('👁️', style: TextStyle(fontSize: 9)),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _onCellTap(TerritoryGameState g, int idx) {
    HapticFeedback.selectionClick();
    if (_inTutorial) {
      _handleTutorialTap(idx);
      return;
    }

    if (g.phase == TerritoryPhase.opening) {
      if (_openingLocked || !g.board[idx].isEmpty) return;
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
      _submitMove(
        uid: widget.myUid,
        targetIndex: idx,
        special: TerritorySpecialMove.bomb,
      );
      return;
    }

    if (!g.board[idx].isEmpty) return;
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
        : (iWon ? 'Meow, you won today!' : 'My turn next time!');
    final myBd = g.scoreFor(widget.myUid);
    final pBd = g.scoreFor(widget.partnerUid);
    final league = g.leaguePointsEarned();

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
              '${widget.myName}: ${myBd.total} pts (+${league[widget.myUid] ?? 0} league) · '
              '${widget.partnerName}: ${pBd.total} pts (+${league[widget.partnerUid] ?? 0} league)',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: palette.secondaryText),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: palette.accentColor,
                    foregroundColor: palette.onAccentText,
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
