import 'dart:math' as math;
import 'seeded_rng.dart';

class TerritoryConstants {
  static const int boardSize = 7;
  static const int cellCount = boardSize * boardSize; // 49
  static const int treasurePairs = 2; // 4 cells symmetric
  static const int treasureMultiplier = 3;
  static const int moveTimerSeconds = 10;
  static const int sprintTriggerEmptyCells = 10;
  static const int sprintTimerSeconds = 5;
  static const int sprintMultiplier = 2;
  static const int comboTriggerStreak = 3;
  static const int comboBonusPoints = 3;
  static const int timeoutsToForfeit = 3;

  static const int winBaseLeaguePoints = 10;
  static const int marginCap = 15;
  static const int loserLeaguePoints = 2;
  static const int drawLeaguePoints = 5;
}

enum TerritorySpecialMove { shield, bomb, spy }

enum TerritoryPhase { opening, playing, finished }

class TerritoryCell {
  final int index;
  final String? ownerUid; // null if empty
  final bool isTreasure;
  final bool isShielded;
  final bool claimedInSprint;

  const TerritoryCell({
    required this.index,
    this.ownerUid,
    this.isTreasure = false,
    this.isShielded = false,
    this.claimedInSprint = false,
  });

  bool get isEmpty => ownerUid == null;

  TerritoryCell copyWith({
    String? ownerUid,
    bool clearOwner = false,
    bool? isTreasure,
    bool? isShielded,
    bool? claimedInSprint,
  }) {
    return TerritoryCell(
      index: index,
      ownerUid: clearOwner ? null : (ownerUid ?? this.ownerUid),
      isTreasure: isTreasure ?? this.isTreasure,
      isShielded: isShielded ?? this.isShielded,
      claimedInSprint: claimedInSprint ?? this.claimedInSprint,
    );
  }
}

class TerritoryMoveResult {
  final TerritoryGameState state;
  final List<int> flippedCells;
  final List<int> bombedCells;
  final List<int> spyHighlights;
  final bool triggeredCombo;
  final bool usedSpecial;
  final TerritorySpecialMove? specialMove;

  const TerritoryMoveResult({
    required this.state,
    this.flippedCells = const [],
    this.bombedCells = const [],
    this.spyHighlights = const [],
    this.triggeredCombo = false,
    this.usedSpecial = false,
    this.specialMove,
  });
}

class TerritoryScoreBreakdown {
  final int baseCells;
  final int treasureBonus;
  final int sprintBonus;
  final int comboBonus;
  int get total => baseCells + treasureBonus + sprintBonus + comboBonus;

  const TerritoryScoreBreakdown({
    required this.baseCells,
    required this.treasureBonus,
    required this.sprintBonus,
    required this.comboBonus,
  });
}

class TerritoryGameState {
  final String playerA;
  final String playerB;
  final int seed;
  final List<TerritoryCell> board;
  final TerritoryPhase phase;
  final String? currentTurnUid;
  final int moveNumber;
  final Map<String, Set<TerritorySpecialMove>> remainingSpecials;
  final Map<String, int> encirclementStreak;
  final Map<String, int> comboPoints;
  final Map<String, int> consecutiveTimeouts;
  final String? forfeitWinnerUid;

  const TerritoryGameState({
    required this.playerA,
    required this.playerB,
    required this.seed,
    required this.board,
    required this.phase,
    required this.currentTurnUid,
    required this.moveNumber,
    required this.remainingSpecials,
    required this.encirclementStreak,
    required this.comboPoints,
    required this.consecutiveTimeouts,
    this.forfeitWinnerUid,
  });

  factory TerritoryGameState.initial({
    required String playerA,
    required String playerB,
    required int seed,
  }) {
    final treasures = _generateSymmetricTreasures(seed);
    final board = List<TerritoryCell>.generate(
      TerritoryConstants.cellCount,
      (i) => TerritoryCell(index: i, isTreasure: treasures.contains(i)),
    );
    return TerritoryGameState(
      playerA: playerA,
      playerB: playerB,
      seed: seed,
      board: board,
      phase: TerritoryPhase.opening,
      currentTurnUid: null,
      moveNumber: 0,
      remainingSpecials: {
        playerA: Set<TerritorySpecialMove>.from(TerritorySpecialMove.values),
        playerB: Set<TerritorySpecialMove>.from(TerritorySpecialMove.values),
      },
      encirclementStreak: {playerA: 0, playerB: 0},
      comboPoints: {playerA: 0, playerB: 0},
      consecutiveTimeouts: {playerA: 0, playerB: 0},
    );
  }

  int get emptyCount => board.where((c) => c.isEmpty).length;
  bool get isSprintActive => emptyCount <= TerritoryConstants.sprintTriggerEmptyCells;
  int get activeTurnSeconds => isSprintActive
      ? TerritoryConstants.sprintTimerSeconds
      : TerritoryConstants.moveTimerSeconds;

  String opponentOf(String uid) => uid == playerA ? playerB : playerA;

  static Set<int> _generateSymmetricTreasures(int seed) {
    final rng = SeededRng(seed);
    final size = TerritoryConstants.boardSize;
    final candidates = <int>[];
    for (var r = 1; r < size - 1; r++) {
      for (var c = 1; c < size - 1; c++) {
        final idx = r * size + c;
        final sym = (size - 1 - r) * size + (size - 1 - c);
        if (idx < sym) {
          candidates.add(idx);
        }
      }
    }
    final shuffled = rng.shuffled(candidates);
    final out = <int>{};
    for (final idx in shuffled.take(TerritoryConstants.treasurePairs)) {
      final r = idx ~/ size;
      final c = idx % size;
      final sym = (size - 1 - r) * size + (size - 1 - c);
      out.add(idx);
      out.add(sym);
    }
    return out;
  }

  /// Resolves the simultaneous opening pick. If both pick the same cell,
  /// both stay empty and the opening repeats. Otherwise, the player who did NOT
  /// own the more central cell moves first (ties broken by seed).
  TerritoryGameState resolveOpening({
    required int pickA,
    required int pickB,
  }) {
    if (phase != TerritoryPhase.opening) return this;
    if (pickA < 0 ||
        pickA >= TerritoryConstants.cellCount ||
        pickB < 0 ||
        pickB >= TerritoryConstants.cellCount) {
      throw ArgumentError('Opening pick out of range');
    }
    if (pickA == pickB) {
      return this;
    }

    final nextBoard = List<TerritoryCell>.from(board);
    nextBoard[pickA] = nextBoard[pickA].copyWith(ownerUid: playerA);
    nextBoard[pickB] = nextBoard[pickB].copyWith(ownerUid: playerB);

    final distA = _centerDistanceSq(pickA);
    final distB = _centerDistanceSq(pickB);
    String firstTurn;
    if (distA < distB) {
      firstTurn = playerB;
    } else if (distB < distA) {
      firstTurn = playerA;
    } else {
      firstTurn = SeededRng(seed ^ 0x9E3779B9).nextBool() ? playerA : playerB;
    }

    return TerritoryGameState(
      playerA: playerA,
      playerB: playerB,
      seed: seed,
      board: nextBoard,
      phase: TerritoryPhase.playing,
      currentTurnUid: firstTurn,
      moveNumber: 1,
      remainingSpecials: remainingSpecials,
      encirclementStreak: encirclementStreak,
      comboPoints: comboPoints,
      consecutiveTimeouts: consecutiveTimeouts,
    );
  }

  static int _centerDistanceSq(int idx) {
    final r = idx ~/ TerritoryConstants.boardSize;
    final c = idx % TerritoryConstants.boardSize;
    const center = TerritoryConstants.boardSize ~/ 2;
    return (r - center) * (r - center) + (c - center) * (c - center);
  }

  /// Applies a turn move (regular claim, special move, or timeout auto-claim).
  TerritoryMoveResult applyMove({
    required String uid,
    int? targetIndex,
    TerritorySpecialMove? special,
    bool isTimeout = false,
  }) {
    if (phase != TerritoryPhase.playing) {
      throw StateError('Game is not in playing phase');
    }
    if (uid != currentTurnUid) {
      throw StateError('Not $uid\'s turn');
    }

    final nextTimeouts = Map<String, int>.from(consecutiveTimeouts);
    if (isTimeout) {
      nextTimeouts[uid] = (nextTimeouts[uid] ?? 0) + 1;
      if (nextTimeouts[uid]! >= TerritoryConstants.timeoutsToForfeit) {
        return TerritoryMoveResult(
          state: TerritoryGameState(
            playerA: playerA,
            playerB: playerB,
            seed: seed,
            board: board,
            phase: TerritoryPhase.finished,
            currentTurnUid: null,
            moveNumber: moveNumber + 1,
            remainingSpecials: remainingSpecials,
            encirclementStreak: encirclementStreak,
            comboPoints: comboPoints,
            consecutiveTimeouts: nextTimeouts,
            forfeitWinnerUid: opponentOf(uid),
          ),
        );
      }
      final empties = board.where((c) => c.isEmpty).map((c) => c.index).toList();
      if (empties.isEmpty) {
        return _finishResult(board, remainingSpecials, encirclementStreak, comboPoints, nextTimeouts);
      }
      final autoIdx = empties[
          SeededRng(seed ^ moveNumber ^ SeededRng.stableStringHash(uid))
              .nextInt(empties.length)];
      return _applyClaim(
        uid: uid,
        cellIndex: autoIdx,
        nextTimeouts: nextTimeouts,
      );
    }

    nextTimeouts[uid] = 0;

    if (special != null) {
      final avail = remainingSpecials[uid] ?? const <TerritorySpecialMove>{};
      if (!avail.contains(special)) {
        throw StateError('Special move $special already used');
      }
      final nextSpecials = {
        playerA: Set<TerritorySpecialMove>.from(remainingSpecials[playerA] ?? {}),
        playerB: Set<TerritorySpecialMove>.from(remainingSpecials[playerB] ?? {}),
      };
      nextSpecials[uid]!.remove(special);

      if (special == TerritorySpecialMove.spy) {
        // Spy reveals the 3 empty cells that would score opponent the most next turn,
        // and does not consume the player's claim? Wait: spec says:
        // "Special moves: each player has three, each usable once per match."
        // "Visible only to the spy user, only for that turn; the shared rules engine on the spy user's phone computes the three cells."
        // Spy is an intel overlay usable before claiming, or returns highlights!
        final highlights = computeSpyTargets(uid);
        return TerritoryMoveResult(
          state: TerritoryGameState(
            playerA: playerA,
            playerB: playerB,
            seed: seed,
            board: board,
            phase: phase,
            currentTurnUid: currentTurnUid,
            moveNumber: moveNumber,
            remainingSpecials: nextSpecials,
            encirclementStreak: encirclementStreak,
            comboPoints: comboPoints,
            consecutiveTimeouts: nextTimeouts,
          ),
          spyHighlights: highlights,
          usedSpecial: true,
          specialMove: TerritorySpecialMove.spy,
        );
      }

      if (targetIndex == null || targetIndex < 0 || targetIndex >= TerritoryConstants.cellCount) {
        throw ArgumentError('Target cell out of range');
      }

      if (special == TerritorySpecialMove.shield) {
        if (board[targetIndex].ownerUid != uid || board[targetIndex].isShielded) {
          throw StateError('Shield must target your own unshielded cell');
        }
        final nextBoard = List<TerritoryCell>.from(board);
        nextBoard[targetIndex] = nextBoard[targetIndex].copyWith(isShielded: true);
        final nextStreak = Map<String, int>.from(encirclementStreak)..[uid] = 0;
        return _advanceTurn(
          nextBoard: nextBoard,
          nextSpecials: nextSpecials,
          nextStreak: nextStreak,
          nextCombos: comboPoints,
          nextTimeouts: nextTimeouts,
          usedSpecial: true,
          specialMove: TerritorySpecialMove.shield,
        );
      }

      if (special == TerritorySpecialMove.bomb) {
        final nextBoard = List<TerritoryCell>.from(board);
        final bombed = <int>[];
        final r = targetIndex ~/ TerritoryConstants.boardSize;
        final c = targetIndex % TerritoryConstants.boardSize;
        for (final delta in const [
          [-1, 0],
          [1, 0],
          [0, -1],
          [0, 1],
        ]) {
          final nr = r + delta[0];
          final nc = c + delta[1];
          if (nr >= 0 &&
              nr < TerritoryConstants.boardSize &&
              nc >= 0 &&
              nc < TerritoryConstants.boardSize) {
            final nIdx = nr * TerritoryConstants.boardSize + nc;
            if (!nextBoard[nIdx].isEmpty && !nextBoard[nIdx].isShielded) {
              nextBoard[nIdx] = nextBoard[nIdx].copyWith(clearOwner: true, claimedInSprint: false);
              bombed.add(nIdx);
            }
          }
        }
        var flipped = const <int>[];
        var triggeredCombo = false;
        final nextStreak = Map<String, int>.from(encirclementStreak);
        final nextCombos = Map<String, int>.from(comboPoints);
        if (nextBoard[targetIndex].isEmpty) {
          final sprint = isSprintActive;
          nextBoard[targetIndex] = nextBoard[targetIndex].copyWith(
            ownerUid: uid,
            claimedInSprint: sprint,
          );
          flipped = _applyEncirclement(nextBoard, targetIndex, uid, sprint);
          if (flipped.isNotEmpty) {
            nextStreak[uid] = (nextStreak[uid] ?? 0) + 1;
            if (nextStreak[uid]! >= TerritoryConstants.comboTriggerStreak) {
              nextCombos[uid] = (nextCombos[uid] ?? 0) + TerritoryConstants.comboBonusPoints;
              nextStreak[uid] = 0;
              triggeredCombo = true;
            }
          } else {
            nextStreak[uid] = 0;
          }
        } else {
          nextStreak[uid] = 0;
        }
        return _advanceTurn(
          nextBoard: nextBoard,
          nextSpecials: nextSpecials,
          nextStreak: nextStreak,
          nextCombos: nextCombos,
          nextTimeouts: nextTimeouts,
          flippedCells: flipped,
          bombedCells: bombed,
          triggeredCombo: triggeredCombo,
          usedSpecial: true,
          specialMove: TerritorySpecialMove.bomb,
        );
      }
    }

    if (targetIndex == null || targetIndex < 0 || targetIndex >= TerritoryConstants.cellCount) {
      throw ArgumentError('Target cell out of range');
    }
    if (!board[targetIndex].isEmpty) {
      throw StateError('Cell $targetIndex is already claimed');
    }

    return _applyClaim(
      uid: uid,
      cellIndex: targetIndex,
      nextTimeouts: nextTimeouts,
    );
  }

  TerritoryMoveResult _applyClaim({
    required String uid,
    required int cellIndex,
    required Map<String, int> nextTimeouts,
  }) {
    final sprint = isSprintActive;
    final nextBoard = List<TerritoryCell>.from(board);
    nextBoard[cellIndex] = nextBoard[cellIndex].copyWith(
      ownerUid: uid,
      claimedInSprint: sprint,
    );

    final flipped = _applyEncirclement(nextBoard, cellIndex, uid, sprint);
    final nextStreak = Map<String, int>.from(encirclementStreak);
    final nextCombos = Map<String, int>.from(comboPoints);
    var triggeredCombo = false;

    if (flipped.isNotEmpty) {
      nextStreak[uid] = (nextStreak[uid] ?? 0) + 1;
      if (nextStreak[uid]! >= TerritoryConstants.comboTriggerStreak) {
        nextCombos[uid] = (nextCombos[uid] ?? 0) + TerritoryConstants.comboBonusPoints;
        nextStreak[uid] = 0;
        triggeredCombo = true;
      }
    } else {
      nextStreak[uid] = 0;
    }

    // 2x2 territory fortress bonus (+1 combo pt) on tactical placement moves
    if (flipped.isEmpty && _completesTwoByTwoBlock(nextBoard, cellIndex, uid)) {
      nextCombos[uid] = (nextCombos[uid] ?? 0) + 1;
      triggeredCombo = true;
    }

    return _advanceTurn(
      nextBoard: nextBoard,
      nextSpecials: remainingSpecials,
      nextStreak: nextStreak,
      nextCombos: nextCombos,
      nextTimeouts: nextTimeouts,
      flippedCells: flipped,
      triggeredCombo: triggeredCombo,
    );
  }

  static bool _completesTwoByTwoBlock(
    List<TerritoryCell> board,
    int cellIndex,
    String uid,
  ) {
    const size = TerritoryConstants.boardSize;
    final r = cellIndex ~/ size;
    final c = cellIndex % size;
    for (final dr in const [-1, 0]) {
      for (final dc in const [-1, 0]) {
        final r0 = r + dr;
        final c0 = c + dc;
        if (r0 < 0 || c0 < 0 || r0 + 1 >= size || c0 + 1 >= size) continue;
        if (board[r0 * size + c0].ownerUid == uid &&
            board[r0 * size + c0 + 1].ownerUid == uid &&
            board[(r0 + 1) * size + c0].ownerUid == uid &&
            board[(r0 + 1) * size + c0 + 1].ownerUid == uid) {
          return true;
        }
      }
    }
    return false;
  }

  TerritoryMoveResult _advanceTurn({
    required List<TerritoryCell> nextBoard,
    required Map<String, Set<TerritorySpecialMove>> nextSpecials,
    required Map<String, int> nextStreak,
    required Map<String, int> nextCombos,
    required Map<String, int> nextTimeouts,
    List<int> flippedCells = const [],
    List<int> bombedCells = const [],
    bool triggeredCombo = false,
    bool usedSpecial = false,
    TerritorySpecialMove? specialMove,
  }) {
    final boardFull = nextBoard.every((c) => !c.isEmpty);
    if (boardFull) {
      return _finishResult(
        nextBoard,
        nextSpecials,
        nextStreak,
        nextCombos,
        nextTimeouts,
        flippedCells: flippedCells,
        bombedCells: bombedCells,
        triggeredCombo: triggeredCombo,
        usedSpecial: usedSpecial,
        specialMove: specialMove,
      );
    }

    return TerritoryMoveResult(
      state: TerritoryGameState(
        playerA: playerA,
        playerB: playerB,
        seed: seed,
        board: nextBoard,
        phase: TerritoryPhase.playing,
        currentTurnUid: opponentOf(currentTurnUid!),
        moveNumber: moveNumber + 1,
        remainingSpecials: nextSpecials,
        encirclementStreak: nextStreak,
        comboPoints: nextCombos,
        consecutiveTimeouts: nextTimeouts,
      ),
      flippedCells: flippedCells,
      bombedCells: bombedCells,
      triggeredCombo: triggeredCombo,
      usedSpecial: usedSpecial,
      specialMove: specialMove,
    );
  }

  TerritoryMoveResult _finishResult(
    List<TerritoryCell> nextBoard,
    Map<String, Set<TerritorySpecialMove>> nextSpecials,
    Map<String, int> nextStreak,
    Map<String, int> nextCombos,
    Map<String, int> nextTimeouts, {
    List<int> flippedCells = const [],
    List<int> bombedCells = const [],
    bool triggeredCombo = false,
    bool usedSpecial = false,
    TerritorySpecialMove? specialMove,
  }) {
    return TerritoryMoveResult(
      state: TerritoryGameState(
        playerA: playerA,
        playerB: playerB,
        seed: seed,
        board: nextBoard,
        phase: TerritoryPhase.finished,
        currentTurnUid: null,
        moveNumber: moveNumber + 1,
        remainingSpecials: nextSpecials,
        encirclementStreak: nextStreak,
        comboPoints: nextCombos,
        consecutiveTimeouts: nextTimeouts,
      ),
      flippedCells: flippedCells,
      bombedCells: bombedCells,
      triggeredCombo: triggeredCombo,
      usedSpecial: usedSpecial,
      specialMove: specialMove,
    );
  }

  static List<int> _applyEncirclement(
    List<TerritoryCell> nextBoard,
    int placedIdx,
    String uid,
    bool sprint,
  ) {
    const size = TerritoryConstants.boardSize;
    final r = placedIdx ~/ size;
    final c = placedIdx % size;
    final flipped = <int>[];

    for (final dir in const [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ]) {
      final line = <int>[];
      var nr = r + dir[0];
      var nc = c + dir[1];
      var closed = false;

      while (nr >= 0 && nr < size && nc >= 0 && nc < size) {
        final idx = nr * size + nc;
        final cell = nextBoard[idx];
        if (cell.isEmpty) {
          break;
        }
        if (cell.ownerUid == uid) {
          closed = true;
          break;
        }
        line.add(idx);
        nr += dir[0];
        nc += dir[1];
      }

      if (closed && line.isNotEmpty) {
        for (final fIdx in line) {
          if (!nextBoard[fIdx].isShielded) {
            nextBoard[fIdx] = nextBoard[fIdx].copyWith(
              ownerUid: uid,
              claimedInSprint: sprint || nextBoard[fIdx].claimedInSprint,
            );
            flipped.add(fIdx);
          }
        }
      }
    }
    return flipped;
  }

  /// Previews the cells that would be flipped and net score delta for claiming [cellIndex].
  ({List<int> flippedCells, int scoreDelta}) previewClaim(String uid, int cellIndex) {
    if (cellIndex < 0 ||
        cellIndex >= TerritoryConstants.cellCount ||
        !board[cellIndex].isEmpty) {
      return (flippedCells: const <int>[], scoreDelta: 0);
    }
    final before = scoreFor(uid).total;
    final res = _applyClaim(
      uid: uid,
      cellIndex: cellIndex,
      nextTimeouts: Map<String, int>.from(consecutiveTimeouts)..[uid] = 0,
    );
    final after = res.state.scoreFor(uid).total;
    return (flippedCells: res.flippedCells, scoreDelta: after - before);
  }

  /// Previews the opponent/empty cells affected by bombing around [targetIndex].
  List<int> previewBombTargets(int targetIndex) {
    if (targetIndex < 0 || targetIndex >= TerritoryConstants.cellCount) {
      return const [];
    }
    final affected = <int>[];
    final r = targetIndex ~/ TerritoryConstants.boardSize;
    final c = targetIndex % TerritoryConstants.boardSize;
    for (final delta in const [
      [-1, 0],
      [1, 0],
      [0, -1],
      [0, 1],
    ]) {
      final nr = r + delta[0];
      final nc = c + delta[1];
      if (nr >= 0 &&
          nr < TerritoryConstants.boardSize &&
          nc >= 0 &&
          nc < TerritoryConstants.boardSize) {
        final nIdx = nr * TerritoryConstants.boardSize + nc;
        if (!board[nIdx].isEmpty && !board[nIdx].isShielded) {
          affected.add(nIdx);
        }
      }
    }
    return affected;
  }

  /// Computes the 3 empty cells that would score the opponent the most on their next turn.
  List<int> computeSpyTargets(String spyUid) {
    final opp = opponentOf(spyUid);
    final scored = <({int idx, int gain})>[];
    for (final cell in board) {
      if (!cell.isEmpty) continue;
      final sim = List<TerritoryCell>.from(board);
      sim[cell.index] = sim[cell.index].copyWith(ownerUid: opp);
      final flips = _applyEncirclement(sim, cell.index, opp, isSprintActive);
      var gain = cell.isTreasure ? TerritoryConstants.treasureMultiplier : 1;
      for (final f in flips) {
        gain += board[f].isTreasure ? TerritoryConstants.treasureMultiplier : 1;
      }
      scored.add((idx: cell.index, gain: gain));
    }
    scored.sort((a, b) => b.gain.compareTo(a.gain));
    return scored.take(3).map((e) => e.idx).toList();
  }

  TerritoryScoreBreakdown scoreFor(String uid) {
    var base = 0;
    var treasure = 0;
    var sprint = 0;
    for (final cell in board) {
      if (cell.ownerUid != uid) continue;
      var pts = 1;
      if (cell.isTreasure) {
        pts *= TerritoryConstants.treasureMultiplier;
        treasure += pts - 1;
      }
      if (cell.claimedInSprint) {
        final doubled = pts * TerritoryConstants.sprintMultiplier;
        sprint += doubled - pts;
      }
      base += 1;
    }
    return TerritoryScoreBreakdown(
      baseCells: base,
      treasureBonus: treasure,
      sprintBonus: sprint,
      comboBonus: comboPoints[uid] ?? 0,
    );
  }

  String? get winnerUid {
    if (phase != TerritoryPhase.finished) return null;
    if (forfeitWinnerUid != null) return forfeitWinnerUid;
    final a = scoreFor(playerA).total;
    final b = scoreFor(playerB).total;
    if (a > b) return playerA;
    if (b > a) return playerB;
    return null; // draw
  }

  Map<String, int> leaguePointsEarned() {
    if (phase != TerritoryPhase.finished) return {playerA: 0, playerB: 0};
    final w = winnerUid;
    if (w == null) {
      return {
        playerA: TerritoryConstants.drawLeaguePoints,
        playerB: TerritoryConstants.drawLeaguePoints,
      };
    }
    final l = opponentOf(w);
    final margin = (scoreFor(w).total - scoreFor(l).total).abs();
    final winPts = TerritoryConstants.winBaseLeaguePoints +
        math.min<int>(margin, TerritoryConstants.marginCap);
    return {
      w: winPts,
      l: TerritoryConstants.loserLeaguePoints,
    };
  }
}
