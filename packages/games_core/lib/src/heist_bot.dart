import 'dart:math' as math;
import 'bot_policy.dart';
import 'heist.dart';
import 'seeded_rng.dart';

/// Pure strategic bot for Heist supporting both Thief and Guard roles.
/// Uses only public/role-allowed information and obeys all HeistEngine rules.
class HeistBot {
  static int chooseTreasureRoom({
    required HeistFloorPlan plan,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    final candidates = <int>[];
    for (var r = 1; r < HeistConstants.roomCount; r++) {
      final d = plan.distance(HeistConstants.entranceRoom, r);
      if (d >= 4 && d <= 8) candidates.add(r);
    }
    if (candidates.isEmpty) return 21;
    if (difficulty == BotDifficulty.easy) {
      return candidates[rng.nextInt(candidates.length)];
    }
    // Prefer well-connected rooms with >= 3 doors
    candidates.sort((a, b) => plan.adjacency[b].length.compareTo(plan.adjacency[a].length));
    final pool = candidates.take(difficulty == BotDifficulty.hard ? 4 : 8).toList();
    return pool[rng.nextInt(pool.length)];
  }

  static Set<int> chooseCameras({
    required HeistFloorPlan plan,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    final rooms = List<int>.generate(HeistConstants.roomCount - 1, (i) => i + 1);
    rooms.sort((a, b) {
      final degCmp = plan.adjacency[b].length.compareTo(plan.adjacency[a].length);
      if (degCmp != 0) return degCmp;
      final dA = (plan.distance(0, a) - 4).abs();
      final dB = (plan.distance(0, b) - 4).abs();
      return dA.compareTo(dB);
    });
    final pool = rooms.take(difficulty == BotDifficulty.easy ? 16 : 8).toList();
    final shuffled = rng.shuffled(pool);
    return shuffled.take(HeistConstants.cameraCount).toSet();
  }

  static HeistThiefAction chooseThiefAction({
    required HeistFloorPlan plan,
    required int thiefRoom,
    required int patrolRoom,
    required int treasureRoom,
    required bool hasTreasure,
    required int decoysLeft,
    required int hidesLeft,
    required int dashesLeft,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    // Grab treasure immediately when standing on it
    if (!hasTreasure && thiefRoom == treasureRoom) {
      return HeistThiefAction(targetRoom: thiefRoom, grabTreasure: true);
    }

    final goalRoom = hasTreasure ? HeistConstants.entranceRoom : treasureRoom;
    final adj = plan.adjacency[thiefRoom].toList();
    final options = <int>{thiefRoom, ...adj}.toList();

    // If dash available in Medium/Hard, include 2-step rooms when fleeing or rushing exit
    final twoStep = <int>{};
    if (dashesLeft > 0 && difficulty != BotDifficulty.easy) {
      for (final mid in adj) {
        for (final far in plan.adjacency[mid]) {
          if (far != thiefRoom && !adj.contains(far)) {
            twoStep.add(far);
          }
        }
      }
    }

    final scored = <({HeistThiefAction action, double score})>[];

    for (final room in options) {
      final distGoal = plan.distance(room, goalRoom);
      final distPatrol = plan.distance(room, patrolRoom);
      var score = -distGoal * 3.0;

      if (difficulty != BotDifficulty.easy) {
        if (room == patrolRoom) score -= 25.0;
        if (distPatrol <= 1) score -= 6.0;
        if (distPatrol >= 3) score += 2.0;
      }

      // Avoid swapping into patrol
      if (room == patrolRoom && plan.areConnected(thiefRoom, patrolRoom)) {
        score -= 18.0;
      }

      HeistTool? tool;
      int? decoyRoom;
      if (difficulty == BotDifficulty.hard &&
          hidesLeft > 0 &&
          distPatrol <= 2 &&
          rng.nextDouble() < 0.35) {
        tool = HeistTool.hide;
        score += 1.5;
      } else if (difficulty != BotDifficulty.easy &&
          decoysLeft > 0 &&
          distPatrol <= 2 &&
          rng.nextDouble() < 0.25) {
        tool = HeistTool.decoy;
        final other = (thiefRoom + 7) % HeistConstants.roomCount;
        decoyRoom = other;
        score += 1.0;
      }

      scored.add((
        action: HeistThiefAction(
          targetRoom: room,
          tool: tool,
          decoyRoom: decoyRoom,
        ),
        score: score,
      ));
    }

    for (final far in twoStep) {
      final distGoal = plan.distance(far, goalRoom);
      final distPatrol = plan.distance(far, patrolRoom);
      var score = -distGoal * 3.0 + 1.5;
      if (far == patrolRoom) score -= 25.0;
      if (distPatrol >= 3) score += 2.5;
      if (hasTreasure && far == HeistConstants.entranceRoom) score += 20.0;
      scored.add((
        action: HeistThiefAction(targetRoom: far, tool: HeistTool.dash),
        score: score,
      ));
    }

    scored.sort((a, b) => b.score.compareTo(a.score));
    if (difficulty == BotDifficulty.easy && scored.length > 1 && rng.nextDouble() < 0.30) {
      final cap = math.min(3, scored.length);
      return scored[rng.nextInt(cap)].action;
    }
    return scored.first.action;
  }

  static HeistGuardAction chooseGuardAction({
    required HeistFloorPlan plan,
    required int patrolRoom,
    required Set<int> remainingCameras,
    required int? knownThiefRoom,
    required int? alarmQuarter,
    required int turnNumber,
    required BotDifficulty difficulty,
    required SeededRng rng,
  }) {
    final options = <int>{patrolRoom, ...plan.adjacency[patrolRoom]}.toList();
    final scored = <({int room, double score})>[];

    for (final room in options) {
      var score = 0.0;
      if (knownThiefRoom != null) {
        score -= plan.distance(room, knownThiefRoom) * 3.0;
      } else if (alarmQuarter != null) {
        // Move toward the alerted quarter or cut off entrance
        final qCenter = switch (alarmQuarter) {
          0 => 7,
          1 => 10,
          2 => 25,
          _ => 28,
        };
        score -= plan.distance(room, qCenter) * 1.6;
        score -= plan.distance(room, HeistConstants.entranceRoom) * 1.1;
      } else {
        // Patrol high-connectivity middle rooms
        score += plan.adjacency[room].length * 1.2;
        if (room == patrolRoom) score -= 0.8; // avoid standing still
      }
      if (difficulty == BotDifficulty.easy) {
        score += (rng.nextDouble() - 0.5) * 3.0;
      }
      scored.add((room: room, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final chosenRoom = scored.first.room;

    int? camCheck;
    if (remainingCameras.isNotEmpty &&
        (turnNumber % 2 == 0 || alarmQuarter != null) &&
        difficulty != BotDifficulty.easy) {
      final camList = remainingCameras.toList();
      if (alarmQuarter != null) {
        final inQuarter = camList
            .where((c) => HeistEngine.quarterForRoom(c) == alarmQuarter)
            .toList();
        camCheck = inQuarter.isNotEmpty
            ? inQuarter[rng.nextInt(inQuarter.length)]
            : camList[rng.nextInt(camList.length)];
      } else {
        camCheck = camList[rng.nextInt(camList.length)];
      }
    }

    return HeistGuardAction(
      patrolTargetRoom: chosenRoom,
      cameraCheckRoom: camCheck,
    );
  }
}
