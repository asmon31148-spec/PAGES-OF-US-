import 'dart:async';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';
import '../../../data/services/firebase_service.dart';
import '../../../data/services/supabase_service.dart';

class PlayroomPresence {
  final String uid;
  final bool online;
  final String screen; // 'playroom' | 'app' | 'offline'
  final int heartbeatAtMs;

  const PlayroomPresence({
    required this.uid,
    required this.online,
    required this.screen,
    required this.heartbeatAtMs,
  });

  bool isLiveInPlayroom(int serverNowMs) {
    return online &&
        screen == 'playroom' &&
        heartbeatAtMs > 0 &&
        (serverNowMs - heartbeatAtMs) < 20000;
  }

  bool isOnlineElsewhere(int serverNowMs) {
    return online &&
        screen != 'playroom' &&
        heartbeatAtMs > 0 &&
        (serverNowMs - heartbeatAtMs) < 60000;
  }

  factory PlayroomPresence.fromMap(String uid, Map<dynamic, dynamic>? raw) {
    if (raw == null) {
      return PlayroomPresence(
        uid: uid,
        online: false,
        screen: 'offline',
        heartbeatAtMs: 0,
      );
    }
    return PlayroomPresence(
      uid: uid,
      online: raw['online'] == true,
      screen: raw['screen']?.toString() ?? 'offline',
      heartbeatAtMs: (raw['heartbeatAt'] as num?)?.toInt() ?? 0,
    );
  }
}

class PlayroomRtdbService {
  PlayroomRtdbService._();
  static final PlayroomRtdbService instance = PlayroomRtdbService._();

  DatabaseReference get _root => FirebaseDatabase.instance.ref('games');

  int _serverOffsetMs = 0;
  StreamSubscription<DatabaseEvent>? _offsetSub;
  StreamSubscription<DatabaseEvent>? _connSub;
  Timer? _heartbeatTimer;
  String? _activeUid;
  String _currentScreen = 'app';

  int get serverNowMs => DateTime.now().millisecondsSinceEpoch + _serverOffsetMs;

  void startClockOffsetSync() {
    _offsetSub?.cancel();
    _offsetSub = FirebaseDatabase.instance
        .ref('.info/serverTimeOffset')
        .onValue
        .listen((event) {
      final v = event.snapshot.value;
      if (v is num) {
        _serverOffsetMs = v.toInt();
      }
    }, onError: (_) {});
  }

  void enterPlayroomPresence(String uid) {
    if (uid.isEmpty) return;
    _activeUid = uid;
    _currentScreen = 'playroom';
    startClockOffsetSync();

    final ref = _root.child('presence/$uid');
    _connSub?.cancel();
    _connSub = FirebaseDatabase.instance
        .ref('.info/connected')
        .onValue
        .listen((event) {
      if (event.snapshot.value == true && _activeUid == uid) {
        ref.onDisconnect().set({
          'online': false,
          'screen': 'offline',
          'heartbeatAt': ServerValue.timestamp,
        });
        _writePresence(uid, _currentScreen);
      }
    }, onError: (_) {});

    _writePresence(uid, 'playroom');
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (_activeUid != null) {
        _writePresence(_activeUid!, _currentScreen);
      }
    });
  }

  void leavePlayroomPresence() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _connSub?.cancel();
    _connSub = null;
    final uid = _activeUid;
    _currentScreen = 'app';
    if (uid != null && uid.isNotEmpty) {
      _writePresence(uid, 'app');
    }
  }

  Future<void> _writePresence(String uid, String screen) async {
    try {
      await _root.child('presence/$uid').set({
        'online': screen != 'offline',
        'screen': screen,
        'heartbeatAt': ServerValue.timestamp,
      });
    } catch (e) {
      debugPrint('[PlayroomRtdb] presence write error: $e');
    }
  }

  Stream<PlayroomPresence> streamPresence(String uid) {
    if (uid.isEmpty) {
      return Stream.value(const PlayroomPresence(
        uid: '',
        online: false,
        screen: 'offline',
        heartbeatAtMs: 0,
      ));
    }
    return _root.child('presence/$uid').onValue.map((event) {
      final val = event.snapshot.value;
      return PlayroomPresence.fromMap(uid, val is Map ? val : null);
    });
  }

  Stream<Map<String, dynamic>> streamAllLobbies() {
    return _root.child('lobby').onValue.map((event) {
      final val = event.snapshot.value;
      if (val is Map) {
        return val.map((k, v) => MapEntry(k.toString(), v is Map ? Map<String, dynamic>.from(v) : v));
      }
      return <String, dynamic>{};
    });
  }

  Stream<Map<String, dynamic>?> streamLobby(String gameId) {
    return _root.child('lobby/$gameId').onValue.map((event) {
      final val = event.snapshot.value;
      return val is Map ? Map<String, dynamic>.from(val) : null;
    });
  }

  Future<void> openLobby({
    required String gameId,
    required String hostUid,
    required String hostName,
    String? spaceId,
    bool partnerIsLiveInPlayroom = false,
  }) async {
    if (!partnerIsLiveInPlayroom && spaceId != null && spaceId.isNotEmpty) {
      unawaited(sendPlayroomInvitePush(
        spaceId: spaceId,
        senderUid: hostUid,
        senderName: hostName,
        gameId: gameId,
      ));
    }

    await _root.child('lobby/$gameId').set({
      'hostUid': hostUid,
      'hostName': hostName,
      'createdAt': ServerValue.timestamp,
      'expiresAtMs': serverNowMs + const Duration(minutes: 5).inMilliseconds,
      'status': 'waiting',
      'ready': {hostUid: false},
    });
  }

  Future<void> cancelLobby(String gameId) async {
    await _root.child('lobby/$gameId').remove();
  }

  Future<void> setLobbyReady(String gameId, String uid, bool ready) async {
    await _root.child('lobby/$gameId/ready/$uid').set(ready);
  }

  Future<void> attachMatchToLobby(String gameId, String matchId) async {
    await _root.child('lobby/$gameId').update({
      'status': 'active',
      'matchId': matchId,
    });
  }

  Future<void> sendPlayroomInvitePush({
    required String spaceId,
    required String senderUid,
    required String senderName,
    required String gameId,
  }) async {
    final ts = serverNowMs;
    try {
      await SupabaseService.broadcastEvent(
        spaceId: spaceId,
        eventType: 'PLAYROOM_INVITE',
        payload: {
          'senderId': senderUid,
          'senderName': senderName,
          'gameId': gameId,
          'tsMs': ts,
        },
      );
    } catch (_) {}
    try {
      await FirebaseService.saveFeatureDoc(spaceId, 'playroom_invite', {
        'senderId': senderUid,
        'senderName': senderName,
        'gameId': gameId,
        'createdAt': DateTime.now().toIso8601String(),
        'tsMs': ts,
      });
    } catch (e) {
      debugPrint('[PlayroomRtdb] invite push error: $e');
    }
  }

  Future<String> createMatch({
    required String gameId,
    required String playerA,
    required String playerB,
    required int seed,
    Map<String, dynamic> extraMeta = const {},
  }) async {
    final matchId = '${gameId}_${serverNowMs}_$seed';
    await _root.child('matches/$matchId/meta').set({
      'matchId': matchId,
      'gameId': gameId,
      'playerA': playerA,
      'playerB': playerB,
      'seed': seed,
      'status': 'playing',
      'moveNumber': 0,
      'turnNumber': 1,
      'paused': false,
      'pausedBy': null,
      'pausedAtMs': null,
      'createdAt': ServerValue.timestamp,
      ...extraMeta,
    });
    return matchId;
  }

  Stream<Map<String, dynamic>?> streamMatchMeta(String matchId) {
    return _root.child('matches/$matchId/meta').onValue.map((e) {
      final v = e.snapshot.value;
      return v is Map ? Map<String, dynamic>.from(v) : null;
    });
  }

  Stream<Map<int, Map<String, dynamic>>> streamMatchMoves(String matchId) {
    return _root.child('matches/$matchId/moves').onValue.map((e) {
      final v = e.snapshot.value;
      final out = <int, Map<String, dynamic>>{};
      if (v is Map) {
        v.forEach((k, val) {
          final n = int.tryParse(k.toString());
          if (n != null && val is Map) {
            out[n] = Map<String, dynamic>.from(val);
          }
        });
      }
      return out;
    });
  }

  /// Atomic move submission for Territory Grid: succeeds only if moveNumber matches
  /// expected and currentTurnUid matches uid (or timeout auto-move).
  Future<bool> submitTerritoryMoveTransaction({
    required String matchId,
    required int expectedMoveNumber,
    required String expectedTurnUid,
    required String nextTurnUid,
    required int nextTurnSeconds,
    required Map<String, dynamic> movePayload,
    bool finishMatch = false,
  }) async {
    final metaRef = _root.child('matches/$matchId/meta');
    final tx = await metaRef.runTransaction((current) {
      if (current is! Map) return Transaction.abort();
      final curMap = Map<String, dynamic>.from(current);
      if (curMap['status'] != 'playing') return Transaction.abort();
      if ((curMap['moveNumber'] as num?)?.toInt() != expectedMoveNumber) {
        return Transaction.abort();
      }
      if (curMap['currentTurnUid'] != expectedTurnUid) {
        return Transaction.abort();
      }

      curMap['moveNumber'] = expectedMoveNumber + 1;
      curMap['currentTurnUid'] = finishMatch ? null : nextTurnUid;
      curMap['turnDeadlineMs'] =
          finishMatch ? null : serverNowMs + (nextTurnSeconds * 1000);
      if (finishMatch) {
        curMap['status'] = 'finished';
        curMap['finishedAtMs'] = serverNowMs;
      }
      return Transaction.success(curMap);
    });

    if (!tx.committed) return false;

    await _root.child('matches/$matchId/moves/${expectedMoveNumber + 1}').set({
      ...movePayload,
      'moveNumber': expectedMoveNumber + 1,
      'tsMs': ServerValue.timestamp,
    });
    return true;
  }

  /// Lock-and-reveal simultaneous choice helpers (Opening pick, Heist turns, Mind Meld words).
  Future<void> submitSecretAndLock({
    required String matchId,
    required String turnKey,
    required String uid,
    required Map<String, dynamic> secretPayload,
  }) async {
    await _root
        .child('matches/$matchId/secrets/$uid/$turnKey')
        .set(secretPayload);
    await _root.child('matches/$matchId/locks/$turnKey/$uid').set(true);
  }

  Stream<Map<String, bool>> streamLocks(String matchId, String turnKey) {
    return _root.child('matches/$matchId/locks/$turnKey').onValue.map((e) {
      final v = e.snapshot.value;
      final out = <String, bool>{};
      if (v is Map) {
        v.forEach((k, val) {
          out[k.toString()] = val == true;
        });
      }
      return out;
    });
  }

  Future<Map<String, dynamic>?> readSecret({
    required String matchId,
    required String uid,
    required String turnKey,
  }) async {
    final snap =
        await _root.child('matches/$matchId/secrets/$uid/$turnKey').get();
    final v = snap.value;
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  Future<void> writePrivateState({
    required String matchId,
    required String uid,
    required Map<String, dynamic> data,
  }) async {
    await _root.child('matches/$matchId/private/$uid').set(data);
  }

  Future<Map<String, dynamic>?> readPrivateState({
    required String matchId,
    required String uid,
  }) async {
    final snap = await _root.child('matches/$matchId/private/$uid').get();
    final v = snap.value;
    return v is Map ? Map<String, dynamic>.from(v) : null;
  }

  Future<void> updateMatchMeta(String matchId, Map<String, dynamic> patch) async {
    await _root.child('matches/$matchId/meta').update(patch);
  }

  Future<void> pauseMatch(String matchId, String pausedByUid) async {
    await _root.child('matches/$matchId/meta').update({
      'paused': true,
      'pausedBy': pausedByUid,
      'pausedAtMs': serverNowMs,
    });
  }

  Future<void> resumeMatch(String matchId, {int? extendDeadlineByMs}) async {
    final metaRef = _root.child('matches/$matchId/meta');
    await metaRef.runTransaction((current) {
      if (current is! Map) return Transaction.abort();
      final m = Map<String, dynamic>.from(current);
      if (m['paused'] != true) return Transaction.success(m);
      final pausedAt = (m['pausedAtMs'] as num?)?.toInt();
      final oldDeadline = (m['turnDeadlineMs'] as num?)?.toInt();
      if (pausedAt != null && oldDeadline != null) {
        final pauseLen = extendDeadlineByMs ?? (serverNowMs - pausedAt);
        if (pauseLen > 0) {
          m['turnDeadlineMs'] = oldDeadline + pauseLen;
        }
      }
      m['paused'] = false;
      m['pausedBy'] = null;
      m['pausedAtMs'] = null;
      return Transaction.success(m);
    });
  }

  Future<void> abandonMatch(String matchId) async {
    await _root.child('matches/$matchId/meta').update({
      'status': 'abandoned',
      'paused': false,
      'finishedAtMs': serverNowMs,
    });
  }

  /// Writes match result & atomically updates stats (head-to-head, weekly/all-time points, streak).
  Future<void> recordMatchResult({
    required String matchId,
    required String gameId,
    required String playerA,
    required String playerB,
    required String? winnerUid,
    required Map<String, int> leaguePointsByUid,
    required Map<String, dynamic> summary,
  }) async {
    final resultRef = _root.child('matches/$matchId/result');
    final resTx = await resultRef.runTransaction((cur) {
      if (cur != null) return Transaction.abort(); // already recorded
      return Transaction.success({
        'gameId': gameId,
        'winnerUid': winnerUid,
        'leaguePoints': leaguePointsByUid,
        'summary': summary,
        'recordedAt': ServerValue.timestamp,
      });
    });
    if (!resTx.committed) return;

    await _root.child('matches/$matchId/meta').update({
      'status': 'finished',
      'finishedAtMs': serverNowMs,
    });

    final weekKey = _currentWeekKey();
    await _root.child('stats').runTransaction((cur) {
      final stats = cur is Map ? Map<String, dynamic>.from(cur) : <String, dynamic>{};

      void addPoints(String bucketKey, String uid, int pts, bool won) {
        final bucket = stats[bucketKey] is Map
            ? Map<String, dynamic>.from(stats[bucketKey] as Map)
            : <String, dynamic>{};
        final p = bucket[uid] is Map
            ? Map<String, dynamic>.from(bucket[uid] as Map)
            : <String, dynamic>{};
        p['points'] = ((p['points'] as num?)?.toInt() ?? 0) + pts;
        p['wins'] = ((p['wins'] as num?)?.toInt() ?? 0) + (won ? 1 : 0);
        final byGame = p['byGame'] is Map
            ? Map<String, dynamic>.from(p['byGame'] as Map)
            : <String, dynamic>{};
        byGame[gameId] = ((byGame[gameId] as num?)?.toInt() ?? 0) + pts;
        p['byGame'] = byGame;
        bucket[uid] = p;
        stats[bucketKey] = bucket;
      }

      for (final uid in [playerA, playerB]) {
        final pts = leaguePointsByUid[uid] ?? 0;
        final won = winnerUid == uid;
        addPoints('allTime', uid, pts, won);
        addPoints('weekly_$weekKey', uid, pts, won);
      }

      // Head-to-head per game
      final h2h = stats['h2h'] is Map
          ? Map<String, dynamic>.from(stats['h2h'] as Map)
          : <String, dynamic>{};
      final gH2h = h2h[gameId] is Map
          ? Map<String, dynamic>.from(h2h[gameId] as Map)
          : <String, dynamic>{};
      if (winnerUid != null) {
        gH2h[winnerUid] = ((gH2h[winnerUid] as num?)?.toInt() ?? 0) + 1;
        // Streak tracking
        if (stats['streakUid'] == winnerUid) {
          stats['streakCount'] = ((stats['streakCount'] as num?)?.toInt() ?? 0) + 1;
        } else {
          stats['streakUid'] = winnerUid;
          stats['streakCount'] = 1;
        }
      } else {
        gH2h['draws'] = ((gH2h['draws'] as num?)?.toInt() ?? 0) + 1;
      }
      h2h[gameId] = gH2h;
      stats['h2h'] = h2h;
      stats['lastMatchId'] = matchId;
      stats['lastGameId'] = gameId;

      return Transaction.success(stats);
    });
  }

  Future<void> addMindMeldSyncScore(int delta) async {
    if (delta <= 0) return;
    await _root.child('stats/mindMeldSyncScore').runTransaction((cur) {
      final existing = (cur as num?)?.toInt() ?? 0;
      return Transaction.success(existing + delta);
    });
  }

  Future<void> addMindMeldAliasGroup(List<String> words) async {
    if (words.length < 2) return;
    final key = serverNowMs.toString();
    await _root.child('stats/mindMeldAliases/$key').set(words);
  }

  Stream<Map<String, dynamic>> streamStats() {
    return _root.child('stats').onValue.map((e) {
      final v = e.snapshot.value;
      return v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
    });
  }

  Stream<Map<String, bool>> streamTutorialStatus(String uid) {
    if (uid.isEmpty) return Stream.value(const {});
    return _root.child('tutorial/$uid').onValue.map((e) {
      final v = e.snapshot.value;
      final out = <String, bool>{};
      if (v is Map) {
        v.forEach((k, val) => out[k.toString()] = val == true);
      }
      return out;
    });
  }

  Future<void> markTutorialCompleted(String uid, String gameId) async {
    if (uid.isEmpty) return;
    await _root.child('tutorial/$uid/$gameId').set(true);
  }

  String _currentWeekKey() {
    final now = DateTime.fromMillisecondsSinceEpoch(serverNowMs).toUtc();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    return '${monday.year}-${monday.month.toString().padLeft(2, '0')}-${monday.day.toString().padLeft(2, '0')}';
  }

  /// Deletes move logs of finished matches older than 7 days and caps finished matches at 200.
  Future<void> runHousekeeping() async {
    try {
      final snap = await _root.child('matches').get();
      if (snap.value is! Map) return;
      final all = Map<String, dynamic>.from(snap.value as Map);
      final now = serverNowMs;
      const sevenDaysMs = 7 * 24 * 60 * 60 * 1000;
      final finished = <({String id, int finishedAt})>[];

      for (final entry in all.entries) {
        if (entry.value is! Map) continue;
        final m = Map<String, dynamic>.from(entry.value as Map);
        final meta = m['meta'] is Map
            ? Map<String, dynamic>.from(m['meta'] as Map)
            : const <String, dynamic>{};
        final status = meta['status']?.toString();
        if (status == 'finished' || status == 'abandoned') {
          final finAt = (meta['finishedAtMs'] as num?)?.toInt() ?? 0;
          finished.add((id: entry.key, finishedAt: finAt));
          if (finAt > 0 && (now - finAt) > sevenDaysMs && m['moves'] != null) {
            unawaited(_root.child('matches/${entry.key}/moves').remove());
          }
        }
      }

      if (finished.length > 200) {
        finished.sort((a, b) => a.finishedAt.compareTo(b.finishedAt));
        final toDelete = finished.length - 200;
        for (var i = 0; i < toDelete; i++) {
          unawaited(_root.child('matches/${finished[i].id}').remove());
        }
      }
    } catch (_) {}
  }
}
