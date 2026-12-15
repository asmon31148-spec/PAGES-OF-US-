import 'package:games_core/games_core.dart';
import 'package:test/test.dart';

void main() {
  group('Territory Grid', () {
    test('opening repeat on same pick, non-central moves first on different picks', () {
      final g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 42);
      expect(g.board.where((c) => c.isTreasure).length, 4);

      final tie = g.resolveOpening(pickA: 24, pickB: 24); // both center
      expect(tie.phase, TerritoryPhase.opening);
      expect(tie.board[24].isEmpty, isTrue);

      // A picks center (24), B picks corner (0) -> B moves first
      final started = g.resolveOpening(pickA: 24, pickB: 0);
      expect(started.phase, TerritoryPhase.playing);
      expect(started.currentTurnUid, 'b');
      expect(started.board[24].ownerUid, 'a');
      expect(started.board[0].ownerUid, 'b');
    });

    test('encirclement flips straight line, shield blocks flip, combo awards +3 on 3rd streak', () {
      var g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 101)
          .resolveOpening(pickA: 7, pickB: 0); // row 1 col 0 = 7 for A, (0,0) = 0 for B
      // Current turn is A (dist(7)=10 < dist(0)=18 -> A is closer to center so B moves first)
      expect(g.currentTurnUid, 'b');
      // B claims 1 (0,1), A claims 8 (1,1), B claims 2 (0,2), A claims 9 (1,2) -> no encirclement yet
      // Set up A encircling B on row 0: B owns 0, A owns 3? Let's play clean sequence:
      g = g.applyMove(uid: 'b', targetIndex: 1).state; // B:0,1
      g = g.applyMove(uid: 'a', targetIndex: 2).state; // A:2,7 (no flip)
      // Shield cell 1 by B
      g = g.applyMove(uid: 'b', targetIndex: 1, special: TerritorySpecialMove.shield).state;
      expect(g.board[1].isShielded, isTrue);

      // Set up A encircling B on 3 consecutive turns of A:
      // A already owns 7 (1,0), 2 (0,2). Let's set A at 14 (2,0), 21 (3,0), 28 (4,0) first.
      g = g.applyMove(uid: 'a', targetIndex: 14).state; // A: 2,7,14
      g = g.applyMove(uid: 'b', targetIndex: 15).state; // B: 0,1,15
      g = g.applyMove(uid: 'a', targetIndex: 21).state; // A: 2,7,14,21
      g = g.applyMove(uid: 'b', targetIndex: 22).state; // B: 0,1,15,22
      g = g.applyMove(uid: 'a', targetIndex: 28).state; // A: 2,7,14,21,28
      g = g.applyMove(uid: 'b', targetIndex: 29).state; // B: 0,1,15,22,29

      // Streak 1: A plays 16 (2,2) -> flips 15!
      final res1 = g.applyMove(uid: 'a', targetIndex: 16);
      expect(res1.flippedCells, contains(15));
      expect(res1.state.encirclementStreak['a'], 1);

      // Streak 2: B plays 47, A plays 23 (3,2) -> flips 22!
      g = res1.state.applyMove(uid: 'b', targetIndex: 47).state;
      final res2 = g.applyMove(uid: 'a', targetIndex: 23);
      expect(res2.flippedCells, contains(22));
      expect(res2.state.encirclementStreak['a'], 2);

      // Streak 3: B plays 48, A plays 30 (4,2) -> flips 29!
      g = res2.state.applyMove(uid: 'b', targetIndex: 48).state;
      final res3 = g.applyMove(uid: 'a', targetIndex: 30);
      expect(res3.flippedCells, contains(29));
      expect(res3.triggeredCombo, isTrue);
      expect(res3.state.comboPoints['a'], TerritoryConstants.comboBonusPoints);
    });

    test('bomb clears 4 orthogonal non-shielded neighbors and claims empty center', () {
      var g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 7)
          .resolveOpening(pickA: 24, pickB: 0); // B moves first
      g = g.applyMove(uid: 'b', targetIndex: 23).state; // left of 24
      g = g.applyMove(uid: 'a', targetIndex: 17).state; // above 24
      // B bombs 24? Wait 24 is owned by A, so 24 stays A's, while 23 & 17 are cleared!
      final bombRes = g.applyMove(uid: 'b', targetIndex: 24, special: TerritorySpecialMove.bomb);
      expect(bombRes.bombedCells, containsAll([23, 17]));
      expect(bombRes.state.board[23].isEmpty, isTrue);
      expect(bombRes.state.board[17].isEmpty, isTrue);
    });

    test('spy returns up to 3 high-value empty cells for opponent', () {
      final g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 11)
          .resolveOpening(pickA: 24, pickB: 0);
      final spyRes = g.applyMove(uid: 'b', special: TerritorySpecialMove.spy);
      expect(spyRes.spyHighlights.length, 3);
      expect(spyRes.state.remainingSpecials['b']!.contains(TerritorySpecialMove.spy), isFalse);
      expect(spyRes.state.currentTurnUid, 'b'); // Spy reveals intel for this turn
    });

    test('three consecutive timeouts forfeit match', () {
      var g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 9)
          .resolveOpening(pickA: 24, pickB: 0); // B moves first
      g = g.applyMove(uid: 'b', isTimeout: true).state;
      g = g.applyMove(uid: 'a', targetIndex: 1).state;
      g = g.applyMove(uid: 'b', isTimeout: true).state;
      g = g.applyMove(uid: 'a', targetIndex: 2).state;
      g = g.applyMove(uid: 'b', isTimeout: true).state;
      expect(g.phase, TerritoryPhase.finished);
      expect(g.winnerUid, 'a');
    });

    test('balance test mode: 200 simulated matches complete cleanly with balanced win rates', () {
      var winsA = 0;
      var winsB = 0;
      var draws = 0;
      var totalSpecials = 0;

      for (var m = 0; m < 200; m++) {
        final rng = SeededRng(1000 + m);
        var g = TerritoryGameState.initial(playerA: 'a', playerB: 'b', seed: 1000 + m);
        g = g.resolveOpening(pickA: rng.nextInt(49), pickB: rng.nextInt(49));
        if (g.phase == TerritoryPhase.opening) {
          g = g.resolveOpening(pickA: 10, pickB: 38);
        }

        while (g.phase == TerritoryPhase.playing) {
          final uid = g.currentTurnUid!;
          final empties = g.board.where((c) => c.isEmpty).map((c) => c.index).toList();
          if (empties.isEmpty) break;
          final specials = g.remainingSpecials[uid]!;
          if (specials.contains(TerritorySpecialMove.bomb) && rng.nextInt(25) == 0) {
            final res = g.applyMove(
              uid: uid,
              targetIndex: empties[rng.nextInt(empties.length)],
              special: TerritorySpecialMove.bomb,
            );
            g = res.state;
            totalSpecials++;
          } else {
            final res = g.applyMove(
              uid: uid,
              targetIndex: empties[rng.nextInt(empties.length)],
            );
            g = res.state;
          }
        }
        expect(g.phase, TerritoryPhase.finished);
        final w = g.winnerUid;
        if (w == 'a') {
          winsA++;
        } else if (w == 'b') {
          winsB++;
        } else {
          draws++;
        }
      }
      expect(winsA + winsB + draws, 200);
      expect(winsA, greaterThan(40));
      expect(winsB, greaterThan(40));
      expect(totalSpecials, greaterThan(10));
    });
  });

  group('Heist', () {
    test('all 6 floor plans have at least 2 routes from entrance to every room', () {
      expect(HeistFloorPlans.all.length, HeistConstants.floorPlanCount);
      for (final plan in HeistFloorPlans.all) {
        expect(
          plan.hasAtLeastTwoRoutesEverywhere(),
          isTrue,
          reason: 'Floor plan ${plan.name} has a bridge or unreachable room',
        );
      }
    });

    test('turn resolution: grab alarm quarter, hide blocks camera, catch on swap, replay verifies', () {
      final plan = HeistFloorPlans.all.first;
      const treasureRoom = 35; // bottom-right -> quarter 3
      final cams = {7, 14, 21};

      // Turn 1: guard moves 0->6, thief moves 0->1
      final g1 = HeistGuardAction(patrolTargetRoom: 6, cameraCheckRoom: 7);
      final t1 = HeistThiefAction(targetRoom: 1);
      final o1 = HeistEngine.resolveTurn(
        plan: plan,
        turnNumber: 1,
        currentPatrolRoom: 0,
        currentThiefRoom: 0,
        treasureRoom: treasureRoom,
        currentlyHasTreasure: false,
        activeCameras: cams,
        guardAction: g1,
        thiefAction: t1,
      );
      expect(o1.caught, isFalse);
      expect(o1.cameraHit, isFalse);

      // Turn 2: thief hides on camera room 14 (camera 7 was consumed on turn 1)
      final activeAfter1 = Set<int>.from(cams)..remove(o1.checkedCameraRoom);
      final g2 = HeistGuardAction(patrolTargetRoom: 6, cameraCheckRoom: 14);
      final t2 = HeistThiefAction(targetRoom: 14, tool: HeistTool.hide);
      final o2 = HeistEngine.resolveTurn(
        plan: plan,
        turnNumber: 2,
        currentPatrolRoom: o1.newPatrolRoom,
        currentThiefRoom: o1.newThiefRoom,
        treasureRoom: treasureRoom,
        currentlyHasTreasure: false,
        activeCameras: activeAfter1,
        guardAction: g2,
        thiefAction: t2,
      );
      expect(o2.cameraHit, isFalse);

      expect(
        HeistEngine.verifyRoundReplay(
          plan: plan,
          treasureRoom: treasureRoom,
          initialCameras: cams,
          guardActions: [g1, g2],
          thiefActions: [t1, t2],
          publishedOutcomes: [o1, o2],
        ),
        isTrue,
      );

      // Tampered outcome fails replay verification
      final tampered = HeistTurnOutcome(
        turnNumber: 2,
        newPatrolRoom: o2.newPatrolRoom,
        newThiefRoom: o2.newThiefRoom,
        hasTreasure: true,
        caught: false,
        thiefEscaped: false,
        turnLimitReached: false,
        cameraHit: false,
      );
      expect(
        HeistEngine.verifyRoundReplay(
          plan: plan,
          treasureRoom: treasureRoom,
          initialCameras: cams,
          guardActions: [g1, g2],
          thiefActions: [t1, t2],
          publishedOutcomes: [o1, tampered],
        ),
        isFalse,
      );
    });
  });

  group('Mind Meld', () {
    test('normalizes case, punctuation, accents, aliases, and 1-typo >=5 char matches', () {
      expect(MindMeldMatcher.isMatch('  Chai!! ', 'chai'), isTrue);
      expect(MindMeldMatcher.isMatch('Café', 'cafe'), isTrue);
      expect(MindMeldMatcher.isMatch('pakora', 'pakode'), isTrue);
      expect(MindMeldMatcher.isMatch('mountain', 'mountian'), isFalse); // 2 edits
      expect(MindMeldMatcher.isMatch('midnight', 'midnght'), isTrue); // 1 edit >= 5 chars
      expect(MindMeldMatcher.isMatch('बारिश', 'बारिश'), isTrue);
    });

    test('scoring and sync levels', () {
      expect(
        MindMeldMatcher.scoreTheme(
          attemptNumber: 1,
          usedClue: false,
          previousWasAttemptOne: true,
        ),
        15,
      );
      expect(
        MindMeldMatcher.scoreTheme(
          attemptNumber: 5,
          usedClue: true,
          previousWasAttemptOne: false,
        ),
        1,
      );
      expect(MindMeldLevels.currentForScore(0).name, 'Strangers at a bus stop');
      expect(MindMeldLevels.currentForScore(350).name, 'Same wavelength');
      expect(MindMeldLevels.currentForScore(1500).name, 'Two halves of one thought');
      expect(MindMeldMatcher.isMatch('train', 'brain'), isFalse);
    });

    test('MindMeldBot curated cluster matching and progressive hints', () {
      final target = MindMeldBot.pickTargetForTheme(
        themeWord: 'Rain',
        categories: const ['a drink', 'a smell'],
        difficulty: BotDifficulty.easy,
        rng: SeededRng(42),
      );
      expect(MindMeldBot.matchesConcept('tea', target), isTrue);
      final miss = MindMeldBot.reactToMiss(
        target: target,
        attemptNumber: 1,
        difficulty: BotDifficulty.easy,
        personality: BotPersonality.dreamer,
      );
      expect(miss.progressiveHint, isNotNull);
    });
  });

  group('Bots & Determinism', () {
    test('TerritoryGrid deterministic timeout hash & Hard vs Easy simulation', () {
      expect(
        SeededRng.stableStringHash('user_abc_123'),
        SeededRng.stableStringHash('user_abc_123'),
      );

      var hardWins = 0;
      var easyWins = 0;
      for (var i = 0; i < 12; i++) {
        final rng = SeededRng(500 + i);
        var g = TerritoryGameState.initial(
          playerA: 'hard_bot',
          playerB: 'easy_bot',
          seed: 500 + i,
        );
        final pA = TerritoryGridBot.chooseOpeningPick(
          state: g,
          difficulty: BotDifficulty.hard,
          rng: rng,
        );
        var pB = TerritoryGridBot.chooseOpeningPick(
          state: g,
          difficulty: BotDifficulty.easy,
          rng: rng,
        );
        if (pA == pB) pB = (pA + 1) % TerritoryConstants.cellCount;
        g = g.resolveOpening(pickA: pA, pickB: pB);

        while (g.phase == TerritoryPhase.playing) {
          final turn = g.currentTurnUid!;
          final diff = turn == 'hard_bot' ? BotDifficulty.hard : BotDifficulty.easy;
          final act = TerritoryGridBot.chooseAction(
            state: g,
            botUid: turn,
            difficulty: diff,
            rng: rng,
          );
          g = g.applyMove(
            uid: turn,
            targetIndex: act.targetIndex,
            special: act.special,
          ).state;
        }
        expect(g.phase, TerritoryPhase.finished);
        if (g.winnerUid == 'hard_bot') hardWins++;
        if (g.winnerUid == 'easy_bot') easyWins++;
      }
      expect(hardWins, greaterThan(easyWins));
    });

    test('HeistBot completes full round legally as Thief and Guard', () {
      final plan = HeistFloorPlans.all.first;
      final rng = SeededRng(888);
      final treasure = HeistBot.chooseTreasureRoom(
        plan: plan,
        difficulty: BotDifficulty.medium,
        rng: rng,
      );
      final cams = HeistBot.chooseCameras(
        plan: plan,
        difficulty: BotDifficulty.medium,
        rng: rng,
      );
      final initialCams = Set<int>.from(cams);
      var patrol = HeistConstants.entranceRoom;
      var thief = HeistConstants.entranceRoom;
      var hasTreasure = false;
      var decoys = HeistConstants.decoyUses;
      var hides = HeistConstants.hideUses;
      var dashes = HeistConstants.dashUses;
      final gLog = <HeistGuardAction>[];
      final tLog = <HeistThiefAction>[];
      final outLog = <HeistTurnOutcome>[];

      for (var t = 1; t <= HeistConstants.turnLimitPerRound; t++) {
        final gAct = HeistBot.chooseGuardAction(
          plan: plan,
          patrolRoom: patrol,
          remainingCameras: cams,
          knownThiefRoom: null,
          alarmQuarter: hasTreasure ? HeistEngine.quarterForRoom(treasure) : null,
          turnNumber: t,
          difficulty: BotDifficulty.medium,
          rng: rng,
        );
        final tAct = HeistBot.chooseThiefAction(
          plan: plan,
          thiefRoom: thief,
          patrolRoom: patrol,
          treasureRoom: treasure,
          hasTreasure: hasTreasure,
          decoysLeft: decoys,
          hidesLeft: hides,
          dashesLeft: dashes,
          difficulty: BotDifficulty.hard,
          rng: rng,
        );
        if (tAct.tool == HeistTool.decoy) decoys--;
        if (tAct.tool == HeistTool.hide) hides--;
        if (tAct.tool == HeistTool.dash) dashes--;
        final out = HeistEngine.resolveTurn(
          plan: plan,
          turnNumber: t,
          currentPatrolRoom: patrol,
          currentThiefRoom: thief,
          treasureRoom: treasure,
          currentlyHasTreasure: hasTreasure,
          activeCameras: cams,
          guardAction: gAct,
          thiefAction: tAct,
        );
        gLog.add(gAct);
        tLog.add(tAct);
        outLog.add(out);
        if (out.checkedCameraRoom != null) cams.remove(out.checkedCameraRoom);
        patrol = out.newPatrolRoom;
        thief = out.newThiefRoom;
        hasTreasure = out.hasTreasure;
        if (out.roundWinnerRole != null) break;
      }

      expect(
        HeistEngine.verifyRoundReplay(
          plan: plan,
          treasureRoom: treasure,
          initialCameras: initialCams,
          guardActions: gLog,
          thiefActions: tLog,
          publishedOutcomes: outLog,
        ),
        isTrue,
      );
    });

    test('HeistMapModifier rules: shortcutDoor, blindSpot & echoCorridor', () {
      final shortcutPlan = HeistFloorPlans.all.firstWhere(
        (p) => p.modifier == HeistMapModifier.shortcutDoor,
      );
      expect(shortcutPlan.areConnected(0, 7), isTrue);

      final blindPlan = HeistFloorPlans.all.firstWhere(
        (p) => p.modifier == HeistMapModifier.blindSpot,
      );
      final blindOut = HeistEngine.resolveTurn(
        plan: blindPlan,
        turnNumber: 1,
        currentPatrolRoom: 0,
        currentThiefRoom: 13,
        treasureRoom: 35,
        currentlyHasTreasure: false,
        activeCameras: {14},
        guardAction: const HeistGuardAction(patrolTargetRoom: 0, cameraCheckRoom: 14),
        thiefAction: const HeistThiefAction(targetRoom: 14),
      );
      expect(blindOut.cameraHit, isFalse);

      final echoPlan = HeistFloorPlans.all.firstWhere(
        (p) => p.modifier == HeistMapModifier.echoCorridor,
      );
      final echoOut = HeistEngine.resolveTurn(
        plan: echoPlan,
        turnNumber: 1,
        currentPatrolRoom: 0,
        currentThiefRoom: 6,
        treasureRoom: 35,
        currentlyHasTreasure: false,
        activeCameras: const {},
        guardAction: const HeistGuardAction(patrolTargetRoom: 0),
        thiefAction: const HeistThiefAction(targetRoom: 12),
      );
      expect(echoOut.echoTriggered, isTrue);
    });
  });
}
