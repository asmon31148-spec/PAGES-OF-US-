import 'dart:math' as math;
import 'bot_policy.dart';
import 'seeded_rng.dart';
import 'territory_grid.dart';

class TerritoryBotAction {
  final int? targetIndex;
  final TerritorySpecialMove? special;
  final String rationale;

  const TerritoryBotAction({
    this.targetIndex,
    this.special,
    this.rationale = '',
  });
}

/// Pure strategic bot for Territory Grid.
/// Obeys 100% of TerritoryGameState legal-move rules using only public board state.
class TerritoryGridBot {
  static const List<int> _positionalWeights = [
    4, 1, 2, 2, 2, 1, 4,
    1, 1, 2, 3, 2, 1, 1,
    2, 2, 3, 4, 3, 2, 2,
    2, 3, 4, 5, 4, 3, 2,
    2, 2, 3, 4, 3, 2, 2,
    1, 1, 2, 3, 2, 1, 1,
    4, 1, 2, 2, 2, 1, 4,
  ];

  static int chooseOpeningPick({
    required TerritoryGameState state,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    final candidates = <({int idx, double score})>[];
    const size = TerritoryConstants.boardSize;
    for (var i = 0; i < TerritoryConstants.cellCount; i++) {
      final r = i ~/ size;
      final c = i % size;
      final dist = (r - 3).abs() + (c - 3).abs();
      var score = _positionalWeights[i].toDouble();
      if (state.board[i].isTreasure) score += 2.5;
      if (dist <= 2) score += 2.0;
      candidates.add((idx: i, score: score));
    }
    candidates.sort((a, b) => b.score.compareTo(a.score));

    switch (difficulty) {
      case BotDifficulty.easy:
        final pool = candidates.take(25).toList();
        return pool[rng.nextInt(pool.length)].idx;
      case BotDifficulty.medium:
        final pool = candidates.take(8).toList();
        return pool[rng.nextInt(pool.length)].idx;
      case BotDifficulty.hard:
        final pool = candidates.take(4).toList();
        return pool[rng.nextInt(pool.length)].idx;
    }
  }

  static TerritoryBotAction chooseAction({
    required TerritoryGameState state,
    required String botUid,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    if (state.phase != TerritoryPhase.playing || state.currentTurnUid != botUid) {
      throw StateError('Not bot turn or game not in playing phase');
    }

    final candidates = _generateCandidates(state, botUid, difficulty);
    if (candidates.isEmpty) {
      throw StateError('No legal Territory Grid actions available');
    }

    switch (difficulty) {
      case BotDifficulty.easy:
        return _chooseEasy(state, botUid, candidates, rng);
      case BotDifficulty.medium:
        return _chooseMedium(state, botUid, candidates, rng);
      case BotDifficulty.hard:
        return _chooseHard(state, botUid, candidates, rng);
    }
  }

  static List<TerritoryBotAction> _generateCandidates(
    TerritoryGameState state,
    String botUid,
    BotDifficulty difficulty,
  ) {
    final actions = <TerritoryBotAction>[];
    for (final cell in state.board) {
      if (cell.isEmpty) {
        actions.add(TerritoryBotAction(
          targetIndex: cell.index,
          rationale: 'claim_${cell.index}',
        ));
      }
    }

    final specials = state.remainingSpecials[botUid] ?? const <TerritorySpecialMove>{};
    if (difficulty != BotDifficulty.easy) {
      if (specials.contains(TerritorySpecialMove.bomb)) {
        final oppUid = state.opponentOf(botUid);
        for (var i = 0; i < TerritoryConstants.cellCount; i++) {
          final affected = state.previewBombTargets(i);
          var oppHits = 0;
          var ownHits = 0;
          for (final a in affected) {
            if (state.board[a].ownerUid == oppUid) oppHits++;
            if (state.board[a].ownerUid == botUid) ownHits++;
          }
          if (oppHits >= 2 && oppHits > ownHits) {
            actions.add(TerritoryBotAction(
              targetIndex: i,
              special: TerritorySpecialMove.bomb,
              rationale: 'bomb_${i}_hits_$oppHits',
            ));
          }
        }
      }

      if (specials.contains(TerritorySpecialMove.shield)) {
        final ownUnshielded = state.board
            .where((c) => c.ownerUid == botUid && !c.isShielded)
            .toList()
          ..sort((a, b) {
            final scoreA = (a.isTreasure ? 10 : 0) + _positionalWeights[a.index];
            final scoreB = (b.isTreasure ? 10 : 0) + _positionalWeights[b.index];
            return scoreB.compareTo(scoreA);
          });
        for (final c in ownUnshielded.take(3)) {
          actions.add(TerritoryBotAction(
            targetIndex: c.index,
            special: TerritorySpecialMove.shield,
            rationale: 'shield_${c.index}',
          ));
        }
      }
    }

    return actions;
  }

  static TerritoryBotAction _chooseEasy(
    TerritoryGameState state,
    String botUid,
    List<TerritoryBotAction> candidates,
    SeededRng rng,
  ) {
    final scored = <({TerritoryBotAction action, double score})>[];
    for (final a in candidates) {
      final res = state.applyMove(
        uid: botUid,
        targetIndex: a.targetIndex,
        special: a.special,
      );
      final gain = res.state.scoreFor(botUid).total - state.scoreFor(botUid).total;
      final noise = (rng.nextDouble() - 0.5) * 3.0;
      scored.add((action: a, score: gain.toDouble() + noise));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));

    // 30% chance to pick a safe suboptimal move from top 5
    if (scored.length > 2 && rng.nextDouble() < 0.30) {
      final cap = math.min(5, scored.length);
      return scored[1 + rng.nextInt(cap - 1)].action;
    }
    return scored.first.action;
  }

  static TerritoryBotAction _chooseMedium(
    TerritoryGameState state,
    String botUid,
    List<TerritoryBotAction> candidates,
    SeededRng rng,
  ) {
    final oppUid = state.opponentOf(botUid);
    // Order by 1-ply heuristic first and evaluate top 16 with opponent reply
    final ordered = _orderMoves(state, botUid, candidates).take(16).toList();
    final scored = <({TerritoryBotAction action, double score})>[];

    for (final a in ordered) {
      final afterBot = state.applyMove(
        uid: botUid,
        targetIndex: a.targetIndex,
        special: a.special,
      ).state;

      if (afterBot.phase == TerritoryPhase.finished) {
        scored.add((action: a, score: _evaluate(afterBot, botUid)));
        continue;
      }

      var worstForBot = double.infinity;
      final oppMoves = _orderMoves(
        afterBot,
        oppUid,
        _generateCandidates(afterBot, oppUid, BotDifficulty.easy),
      ).take(8);

      for (final oppMove in oppMoves) {
        final afterOpp = afterBot.applyMove(
          uid: oppUid,
          targetIndex: oppMove.targetIndex,
          special: oppMove.special,
        ).state;
        final val = _evaluate(afterOpp, botUid);
        if (val < worstForBot) worstForBot = val;
      }
      if (worstForBot == double.infinity) {
        worstForBot = _evaluate(afterBot, botUid);
      }
      scored.add((action: a, score: worstForBot));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    final bestScore = scored.first.score;
    final nearBest = scored.where((e) => (bestScore - e.score) <= 1.2).toList();
    return nearBest[rng.nextInt(nearBest.length)].action;
  }

  static TerritoryBotAction _chooseHard(
    TerritoryGameState state,
    String botUid,
    List<TerritoryBotAction> candidates,
    SeededRng rng,
  ) {
    final depth = state.emptyCount <= 14 ? 4 : 3;
    final ordered = _orderMoves(state, botUid, candidates).take(14).toList();
    final scored = <({TerritoryBotAction action, double score})>[];

    var alpha = -1e9;
    const beta = 1e9;

    for (final a in ordered) {
      final nextState = state.applyMove(
        uid: botUid,
        targetIndex: a.targetIndex,
        special: a.special,
      ).state;
      final val = _minimax(
        state: nextState,
        botUid: botUid,
        depth: depth - 1,
        alpha: alpha,
        beta: beta,
        maximizing: false,
      );
      if (val > alpha) alpha = val;
      scored.add((action: a, score: val));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    final bestScore = scored.first.score;
    final nearBest = scored.where((e) => (bestScore - e.score) <= 0.6).toList();
    return nearBest[rng.nextInt(nearBest.length)].action;
  }

  static double _minimax({
    required TerritoryGameState state,
    required String botUid,
    required int depth,
    required double alpha,
    required double beta,
    required bool maximizing,
  }) {
    if (depth <= 0 || state.phase == TerritoryPhase.finished) {
      return _evaluate(state, botUid);
    }

    final turnUid = state.currentTurnUid!;
    final raw = <TerritoryBotAction>[];
    for (final c in state.board) {
      if (c.isEmpty) raw.add(TerritoryBotAction(targetIndex: c.index));
    }
    final moves = _orderMoves(state, turnUid, raw).take(10);

    if (maximizing) {
      var best = -1e9;
      var a = alpha;
      for (final m in moves) {
        final next = state.applyMove(uid: turnUid, targetIndex: m.targetIndex).state;
        final val = _minimax(
          state: next,
          botUid: botUid,
          depth: depth - 1,
          alpha: a,
          beta: beta,
          maximizing: false,
        );
        if (val > best) best = val;
        if (best > a) a = best;
        if (beta <= a) break;
      }
      return best;
    } else {
      var best = 1e9;
      var b = beta;
      for (final m in moves) {
        final next = state.applyMove(uid: turnUid, targetIndex: m.targetIndex).state;
        final val = _minimax(
          state: next,
          botUid: botUid,
          depth: depth - 1,
          alpha: alpha,
          beta: b,
          maximizing: true,
        );
        if (val < best) best = val;
        if (best < b) b = best;
        if (b <= alpha) break;
      }
      return best;
    }
  }

  static List<TerritoryBotAction> _orderMoves(
    TerritoryGameState state,
    String uid,
    List<TerritoryBotAction> actions,
  ) {
    final scored = <({TerritoryBotAction action, double score})>[];
    for (final a in actions) {
      final next = state.applyMove(
        uid: uid,
        targetIndex: a.targetIndex,
        special: a.special,
      ).state;
      scored.add((action: a, score: _evaluate(next, uid)));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    return scored.map((e) => e.action).toList();
  }

  static double _evaluate(TerritoryGameState s, String botUid) {
    final oppUid = s.opponentOf(botUid);
    final botScore = s.scoreFor(botUid).total;
    final oppScore = s.scoreFor(oppUid).total;

    if (s.phase == TerritoryPhase.finished) {
      final w = s.winnerUid;
      if (w == botUid) return 10000.0 + (botScore - oppScore);
      if (w == oppUid) return -10000.0 + (botScore - oppScore);
      return 0.0;
    }

    var eval = (botScore - oppScore) * 10.0;

    for (final cell in s.board) {
      if (cell.isEmpty) continue;
      final weight = _positionalWeights[cell.index].toDouble() +
          (cell.isShielded ? 2.5 : 0.0) +
          (cell.isTreasure ? 3.0 : 0.0);
      if (cell.ownerUid == botUid) {
        eval += weight;
      } else {
        eval -= weight;
      }
    }

    eval += (s.encirclementStreak[botUid] ?? 0) * 2.5;
    eval -= (s.encirclementStreak[oppUid] ?? 0) * 2.5;
    eval += (s.remainingSpecials[botUid]?.length ?? 0) * 3.5;
    eval -= (s.remainingSpecials[oppUid]?.length ?? 0) * 3.5;

    return eval;
  }
}
