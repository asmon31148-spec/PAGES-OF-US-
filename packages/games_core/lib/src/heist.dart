import 'dart:collection';
import 'dart:math' as math;
import 'seeded_rng.dart';

class HeistConstants {
  static const int gridSize = 6;
  static const int roomCount = gridSize * gridSize; // 36
  static const int entranceRoom = 0; // top-left (0,0)
  static const int baseRounds = 4;
  static const int turnLimitPerRound = 15;
  static const int turnTimerSeconds = 15;
  static const int cameraCount = 3;
  static const int decoyUses = 2;
  static const int hideUses = 1;
  static const int dashUses = 1;
  static const int floorPlanCount = 6;

  static const int roundWinBasePoints = 10;
  static const int roundTimeoutGuardPoints = 8;

  static const int winBaseLeaguePoints = 10;
  static const int marginCap = 15;
  static const int loserLeaguePoints = 2;
  static const int drawLeaguePoints = 5;
}

enum HeistTool { decoy, hide, dash }

/// Public, symmetric per-mansion tactical modifier shown to both players.
enum HeistMapModifier {
  shortcutDoor('Secret Passage', 'Entrance (0) connects to Room 7'),
  echoCorridor('Echo Corridor', 'Middle hall (12–17) echoes footsteps'),
  blindSpot('Camera Blind Spot', 'Center room 14 shields against camera pings');

  final String title;
  final String description;
  const HeistMapModifier(this.title, this.description);
}

/// 6x6 dollhouse floor plan where doors connect adjacent rooms.
/// Guaranteed 2-edge-connected (no bridges) so every room has >= 2 routes from entrance.
class HeistFloorPlan {
  final int id;
  final String name;
  final List<Set<int>> adjacency;
  final HeistMapModifier modifier;

  const HeistFloorPlan({
    required this.id,
    required this.name,
    required this.adjacency,
    this.modifier = HeistMapModifier.echoCorridor,
  });

  bool areConnected(int a, int b) =>
      a >= 0 && a < HeistConstants.roomCount && adjacency[a].contains(b);

  /// Shortest path distance between two rooms (useful for bots & balance tests).
  int distance(int start, int target) {
    if (start == target) return 0;
    final dist = List<int>.filled(HeistConstants.roomCount, -1);
    final q = Queue<int>()..add(start);
    dist[start] = 0;
    while (q.isNotEmpty) {
      final cur = q.removeFirst();
      for (final nxt in adjacency[cur]) {
        if (dist[nxt] == -1) {
          dist[nxt] = dist[cur] + 1;
          if (nxt == target) return dist[nxt];
          q.add(nxt);
        }
      }
    }
    return 999;
  }

  /// Verifies that every room is reachable from entrance AND no single closed door
  /// disconnects any room (at least 2 edge-disjoint routes from entrance).
  bool hasAtLeastTwoRoutesEverywhere() {
    if (!_allReachable(skipA: -1, skipB: -1)) return false;
    for (var u = 0; u < HeistConstants.roomCount; u++) {
      for (final v in adjacency[u]) {
        if (u < v && !_allReachable(skipA: u, skipB: v)) {
          return false;
        }
      }
    }
    return true;
  }

  bool _allReachable({required int skipA, required int skipB}) {
    final visited = List<bool>.filled(HeistConstants.roomCount, false);
    final q = Queue<int>()..add(HeistConstants.entranceRoom);
    visited[HeistConstants.entranceRoom] = true;
    var count = 1;
    while (q.isNotEmpty) {
      final cur = q.removeFirst();
      for (final nxt in adjacency[cur]) {
        if ((cur == skipA && nxt == skipB) || (cur == skipB && nxt == skipA)) {
          continue;
        }
        if (!visited[nxt]) {
          visited[nxt] = true;
          count++;
          q.add(nxt);
        }
      }
    }
    return count == HeistConstants.roomCount;
  }
}

class HeistFloorPlans {
  static final List<HeistFloorPlan> all = [
    _buildPlan(0, 'Velvet Foyer', modifier: HeistMapModifier.shortcutDoor, blocked: const {
      (7, 8), (14, 15), (20, 21), (26, 27), (10, 16), (19, 25),
    }),
    _buildPlan(1, 'Clockwork Wing', modifier: HeistMapModifier.echoCorridor, blocked: const {
      (8, 9), (13, 19), (15, 16), (22, 28), (25, 26), (11, 17),
    }),
    _buildPlan(2, 'Conservatory', modifier: HeistMapModifier.blindSpot, blocked: const {
      (7, 13), (9, 15), (16, 17), (19, 20), (22, 23), (26, 27),
    }),
    _buildPlan(3, 'Grand Gallery', modifier: HeistMapModifier.shortcutDoor, blocked: const {
      (8, 14), (10, 16), (13, 14), (21, 22), (25, 26), (27, 28),
    }),
    _buildPlan(4, 'Moonlit Library', modifier: HeistMapModifier.echoCorridor, blocked: const {
      (7, 8), (13, 19), (16, 22), (20, 21), (25, 26), (28, 29),
    }),
    _buildPlan(5, 'Attic Labyrinth', modifier: HeistMapModifier.blindSpot, blocked: const {
      (8, 9), (14, 15), (16, 22), (19, 25), (21, 22), (27, 28),
    }),
  ];

  static HeistFloorPlan forSeedAndRound(int seed, int roundNumber) {
    final rng = SeededRng(seed ^ (roundNumber * 0x9E3779B9));
    return all[rng.nextInt(all.length)];
  }

  static HeistFloorPlan _buildPlan(
    int id,
    String name, {
    required HeistMapModifier modifier,
    required Set<(int, int)> blocked,
  }) {
    final adj = List<Set<int>>.generate(HeistConstants.roomCount, (_) => <int>{});
    const n = HeistConstants.gridSize;
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        final u = r * n + c;
        if (c + 1 < n) {
          final v = r * n + (c + 1);
          if (!blocked.contains((u, v)) && !blocked.contains((v, u))) {
            adj[u].add(v);
            adj[v].add(u);
          }
        }
        if (r + 1 < n) {
          final v = (r + 1) * n + c;
          if (!blocked.contains((u, v)) && !blocked.contains((v, u))) {
            adj[u].add(v);
            adj[v].add(u);
          }
        }
      }
    }
    if (modifier == HeistMapModifier.shortcutDoor) {
      adj[0].add(7);
      adj[7].add(0);
    }
    return HeistFloorPlan(
      id: id,
      name: name,
      adjacency: adj,
      modifier: modifier,
    );
  }
}

class HeistThiefAction {
  final int targetRoom; // same room = stay, neighbor = move, or 2 steps if dash
  final bool grabTreasure;
  final HeistTool? tool;
  final int? decoyRoom; // required when tool == decoy

  const HeistThiefAction({
    required this.targetRoom,
    this.grabTreasure = false,
    this.tool,
    this.decoyRoom,
  });
}

class HeistGuardAction {
  final int patrolTargetRoom;
  final int? cameraCheckRoom;

  const HeistGuardAction({
    required this.patrolTargetRoom,
    this.cameraCheckRoom,
  });
}

class HeistTurnOutcome {
  final int turnNumber;
  final int newPatrolRoom;
  final int newThiefRoom;
  final bool hasTreasure;
  final bool caught;
  final bool thiefEscaped;
  final bool turnLimitReached;
  final bool cameraHit;
  final int? checkedCameraRoom;
  final int? alarmQuarter; // 0..3 when treasure grabbed this turn
  final int? pendingDecoyRoomForNextTurn;
  final bool echoTriggered;

  const HeistTurnOutcome({
    required this.turnNumber,
    required this.newPatrolRoom,
    required this.newThiefRoom,
    required this.hasTreasure,
    required this.caught,
    required this.thiefEscaped,
    required this.turnLimitReached,
    required this.cameraHit,
    this.checkedCameraRoom,
    this.alarmQuarter,
    this.pendingDecoyRoomForNextTurn,
    this.echoTriggered = false,
  });

  /// Camera detection reveals the thief's room for that turn and triggers an alarm,
  /// without ending the round.
  int? get cameraAlertRoom => cameraHit ? newThiefRoom : null;

  String? get roundWinnerRole {
    if (caught || turnLimitReached) return 'guard';
    if (thiefEscaped) return 'thief';
    return null;
  }
}

class HeistEngine {
  static int quarterForRoom(int room) {
    final r = room ~/ HeistConstants.gridSize;
    final c = room % HeistConstants.gridSize;
    final top = r < 3;
    final left = c < 3;
    if (top && left) return 0;
    if (top && !left) return 1;
    if (!top && left) return 2;
    return 3;
  }

  static bool isValidThiefMove({
    required HeistFloorPlan plan,
    required int fromRoom,
    required HeistThiefAction action,
  }) {
    if (action.targetRoom < 0 || action.targetRoom >= HeistConstants.roomCount) {
      return false;
    }
    if (action.grabTreasure) {
      return action.targetRoom == fromRoom;
    }
    if (action.targetRoom == fromRoom) return true;
    if (plan.areConnected(fromRoom, action.targetRoom)) return true;
    if (action.tool == HeistTool.dash) {
      for (final mid in plan.adjacency[fromRoom]) {
        if (plan.areConnected(mid, action.targetRoom)) return true;
      }
    }
    return false;
  }

  static bool isValidGuardMove({
    required HeistFloorPlan plan,
    required int fromRoom,
    required HeistGuardAction action,
  }) {
    if (action.patrolTargetRoom < 0 ||
        action.patrolTargetRoom >= HeistConstants.roomCount) {
      return false;
    }
    return action.patrolTargetRoom == fromRoom ||
        plan.areConnected(fromRoom, action.patrolTargetRoom);
  }

  /// Deterministic turn resolution following the spec's 6-step order.
  static HeistTurnOutcome resolveTurn({
    required HeistFloorPlan plan,
    required int turnNumber,
    required int currentPatrolRoom,
    required int currentThiefRoom,
    required int treasureRoom,
    required bool currentlyHasTreasure,
    required Set<int> activeCameras,
    required HeistGuardAction guardAction,
    required HeistThiefAction thiefAction,
  }) {
    final newPatrol = isValidGuardMove(
            plan: plan, fromRoom: currentPatrolRoom, action: guardAction)
        ? guardAction.patrolTargetRoom
        : currentPatrolRoom;

    var newThief = currentThiefRoom;
    var grabbedNow = false;
    var hasTreasure = currentlyHasTreasure;

    if (thiefAction.grabTreasure &&
        currentThiefRoom == treasureRoom &&
        !currentlyHasTreasure) {
      grabbedNow = true;
      hasTreasure = true;
    } else if (isValidThiefMove(
        plan: plan, fromRoom: currentThiefRoom, action: thiefAction)) {
      newThief = thiefAction.targetRoom;
    }

    // 3. Catch check: same room or swapped through the same door.
    final swapped = (newPatrol == currentThiefRoom &&
        newThief == currentPatrolRoom &&
        currentPatrolRoom != currentThiefRoom);
    final caught = (newPatrol == newThief) || swapped;

    // 4. Camera check (Camera Blind Spot modifier shields room 14)
    int? checkedCamera;
    var cameraHit = false;
    final inBlindSpot = plan.modifier == HeistMapModifier.blindSpot && newThief == 14;
    if (guardAction.cameraCheckRoom != null &&
        activeCameras.contains(guardAction.cameraCheckRoom)) {
      checkedCamera = guardAction.cameraCheckRoom;
      if (checkedCamera == newThief &&
          thiefAction.tool != HeistTool.hide &&
          !inBlindSpot) {
        cameraHit = true;
      }
    }

    // 5. Alarm & Echo Corridor check
    final alarmQuarter = grabbedNow ? quarterForRoom(treasureRoom) : null;
    final echoTriggered = plan.modifier == HeistMapModifier.echoCorridor &&
        thiefAction.tool != HeistTool.hide &&
        newThief >= 12 &&
        newThief <= 17 &&
        newThief != currentThiefRoom;

    // 6. Win check
    final escaped = !caught && hasTreasure && newThief == HeistConstants.entranceRoom;
    final turnLimitReached =
        !caught && !escaped && turnNumber >= HeistConstants.turnLimitPerRound;

    final decoyNext = thiefAction.tool == HeistTool.decoy
        ? thiefAction.decoyRoom
        : null;

    return HeistTurnOutcome(
      turnNumber: turnNumber,
      newPatrolRoom: newPatrol,
      newThiefRoom: newThief,
      hasTreasure: hasTreasure,
      caught: caught,
      thiefEscaped: escaped,
      turnLimitReached: turnLimitReached,
      cameraHit: cameraHit,
      checkedCameraRoom: checkedCamera,
      alarmQuarter: alarmQuarter,
      pendingDecoyRoomForNextTurn: decoyNext,
      echoTriggered: echoTriggered,
    );
  }

  static int roundPointsForWinner({
    required int turnNumber,
    required bool turnLimitReached,
  }) {
    if (turnLimitReached) return HeistConstants.roundTimeoutGuardPoints;
    final turnsLeft = math.max(0, HeistConstants.turnLimitPerRound - turnNumber);
    return HeistConstants.roundWinBasePoints + turnsLeft;
  }

  /// Round-end verification: replays every turn from revealed secrets and checks
  /// whether every published turn outcome matches honestly.
  static bool verifyRoundReplay({
    required HeistFloorPlan plan,
    required int treasureRoom,
    required Set<int> initialCameras,
    required List<HeistGuardAction> guardActions,
    required List<HeistThiefAction> thiefActions,
    required List<HeistTurnOutcome> publishedOutcomes,
  }) {
    if (guardActions.length != thiefActions.length ||
        guardActions.length != publishedOutcomes.length) {
      return false;
    }
    var patrol = HeistConstants.entranceRoom;
    var thief = HeistConstants.entranceRoom;
    var hasTreasure = false;
    final cams = Set<int>.from(initialCameras);

    var decoysUsed = 0;
    var hidesUsed = 0;
    var dashesUsed = 0;
    if (initialCameras.length > HeistConstants.cameraCount) return false;

    for (var i = 0; i < publishedOutcomes.length; i++) {
      final ta = thiefActions[i];
      if (ta.tool == HeistTool.decoy) {
        decoysUsed++;
        if (decoysUsed > HeistConstants.decoyUses) return false;
      } else if (ta.tool == HeistTool.hide) {
        hidesUsed++;
        if (hidesUsed > HeistConstants.hideUses) return false;
      } else if (ta.tool == HeistTool.dash) {
        dashesUsed++;
        if (dashesUsed > HeistConstants.dashUses) return false;
      }

      final expected = resolveTurn(
        plan: plan,
        turnNumber: i + 1,
        currentPatrolRoom: patrol,
        currentThiefRoom: thief,
        treasureRoom: treasureRoom,
        currentlyHasTreasure: hasTreasure,
        activeCameras: cams,
        guardAction: guardActions[i],
        thiefAction: ta,
      );
      final pub = publishedOutcomes[i];
      if (expected.caught != pub.caught ||
          expected.hasTreasure != pub.hasTreasure ||
          expected.thiefEscaped != pub.thiefEscaped ||
          expected.turnLimitReached != pub.turnLimitReached ||
          expected.cameraHit != pub.cameraHit ||
          expected.checkedCameraRoom != pub.checkedCameraRoom ||
          expected.alarmQuarter != pub.alarmQuarter ||
          expected.pendingDecoyRoomForNextTurn != pub.pendingDecoyRoomForNextTurn ||
          expected.newPatrolRoom != pub.newPatrolRoom ||
          expected.newThiefRoom != pub.newThiefRoom) {
        return false;
      }
      if (expected.checkedCameraRoom != null) {
        cams.remove(expected.checkedCameraRoom);
      }
      patrol = expected.newPatrolRoom;
      thief = expected.newThiefRoom;
      hasTreasure = expected.hasTreasure;
    }
    return true;
  }

  static Map<String, int> leaguePointsForMatch({
    required String playerA,
    required String playerB,
    required int totalPointsA,
    required int totalPointsB,
  }) {
    if (totalPointsA == totalPointsB) {
      return {
        playerA: HeistConstants.drawLeaguePoints,
        playerB: HeistConstants.drawLeaguePoints,
      };
    }
    final winner = totalPointsA > totalPointsB ? playerA : playerB;
    final loser = winner == playerA ? playerB : playerA;
    final margin = (totalPointsA - totalPointsB).abs();
    return {
      winner: HeistConstants.winBaseLeaguePoints +
          math.min<int>(margin, HeistConstants.marginCap),
      loser: HeistConstants.loserLeaguePoints,
    };
  }
}
