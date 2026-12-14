import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../core/constants/app_constants.dart';
import '../../core/services/device_status_service.dart';

class SupabaseService {
  static SupabaseClient? _client;

  static Future<void> init() async {
    try {
      await Supabase.initialize(
        url: AppConstants.supabaseUrl,
        anonKey: AppConstants.supabaseAnonKey,
        accessToken: () async => await fb.FirebaseAuth.instance.currentUser?.getIdToken(),
      );
      _client = Supabase.instance.client;
    } catch (_) {
      // Fallback if network unavailable on boot
    }
  }

  static SupabaseClient? get client => _client;

  // Third-Party Firebase Auth mode: Firebase Auth manages sessions & JWTs.
  static Stream<AuthState> get authStateChanges => const Stream.empty();
  static User? get currentAuthUser => null;
  static Future<void> signOut() async {}

  /// Automatically mirrors any Firestore space (created, paired, or unpaired)
  /// into Supabase `public.spaces` so RLS works seamlessly for all new & existing users.
  static Future<void> syncSpaceToSupabase({
    required String spaceId,
    required List<String> members,
    String? pairCode,
    String? name,
  }) async {
    try {
      final client = _client;
      if (client == null || spaceId.isEmpty || members.isEmpty) return;
      final creatorId = members.first;
      final partnerId = members.length > 1 ? members[1] : null;
      await client.from('spaces').upsert({
        'id': spaceId,
        'creator_id': creatorId,
        'partner_id': partnerId,
        if (pairCode != null && pairCode.isNotEmpty) 'pair_code': pairCode,
        if (name != null && name.isNotEmpty) 'name': name,
      }, onConflict: 'id');
    } catch (e) {
      debugPrint('[SupabaseService] syncSpaceToSupabase note: $e');
    }
  }

  // Realtime Broadcast Channel
  static RealtimeChannel? _channel;
  static String? _currentSpaceId;
  static final List<Function(Map<String, dynamic> data)> _locationCallbacks = [];
  static final List<Function(Map<String, dynamic> data)> _vaultCallbacks = [];

  // Persistent Event Handlers
  static Function(Map<String, dynamic> data)? _onPulse;
  static Function(Map<String, dynamic> data)? _onHeartbeatPulse;
  static Function(Map<String, dynamic> data)? _onMood;
  static Function(Map<String, dynamic> data)? _onTouchPad;
  static Function(Map<String, dynamic> data)? _onDrawStroke;
  static Function(Map<String, dynamic> data)? _onSyncDrawing;
  static Function(Map<String, dynamic> data)? _onClearDrawing;
  static Function(Map<String, dynamic> data)? _onTouchCountSync;
  static Function(Map<String, dynamic> data)? _onDailyPrompt;
  static Function(Map<String, dynamic> data)? _onPinnedNote;
  static Function(Map<String, dynamic> data)? _onListenInvite;
  static Function(Map<String, dynamic> data)? _onPlayroomInvite;
  static Function(Map<String, dynamic> data)? _onThemeUpdate;
  static Function(Map<String, dynamic> data)? _onGentleMode;
  static Function(Map<String, dynamic> data)? _onPlaylistsUpdate;
  static Function(Map<String, dynamic> data)? _onMusicUpdate;
  static Function(Map<String, dynamic> data)? _onMusicPlayback;
  static Function(Map<String, dynamic> data)? _onProfileUpdate;
  static Function(Map<String, dynamic> data)? _onBucketListUpdate;
  static Function(Map<String, dynamic> data)? _onBatteryStatus;
  static Function(Map<String, dynamic> data)? _onDeviceTelemetry;
  static Function(Map<String, dynamic> data)? _onRequestTelemetry;
  static Function(Map<String, dynamic> data)? _onSecretWhisper;
  static Function(Map<String, dynamic> data)? _onGeofenceEvent;

  static void setPlayroomInviteListener(Function(Map<String, dynamic> data)? callback) {
    _onPlayroomInvite = callback;
  }

  static void setThemeUpdateListener(Function(Map<String, dynamic> data)? callback) {
    _onThemeUpdate = callback;
  }

  static void setMusicSyncListener({
    Function(Map<String, dynamic> data)? onPlaylistsUpdate,
    Function(Map<String, dynamic> data)? onMusicUpdate,
    Function(Map<String, dynamic> data)? onMusicPlayback,
  }) {
    _onPlaylistsUpdate = onPlaylistsUpdate;
    _onMusicUpdate = onMusicUpdate;
    _onMusicPlayback = onMusicPlayback;
  }

  static void setProfileUpdateListener(Function(Map<String, dynamic> data)? callback) {
    _onProfileUpdate = callback;
  }

  static void setBucketListListener(Function(Map<String, dynamic> data)? callback) {
    _onBucketListUpdate = callback;
  }

  static void setBatteryStatusListener(Function(Map<String, dynamic> data)? callback) {
    _onBatteryStatus = callback;
  }

  static void setDeviceTelemetryListener(Function(Map<String, dynamic> data)? callback) {
    _onDeviceTelemetry = callback;
  }

  static void setTelemetryRequestListener(Function(Map<String, dynamic> data)? callback) {
    _onRequestTelemetry = callback;
  }

  static void setSecretWhisperListener(Function(Map<String, dynamic> data)? callback) {
    _onSecretWhisper = callback;
  }

  static void setGeofenceEventListener(Function(Map<String, dynamic> data)? callback) {
    _onGeofenceEvent = callback;
  }

  static void addLocationListener(Function(Map<String, dynamic> data) callback) {
    if (!_locationCallbacks.contains(callback)) {
      _locationCallbacks.add(callback);
    }
  }

  static void removeLocationListener(Function(Map<String, dynamic> data) callback) {
    _locationCallbacks.remove(callback);
  }

  static void addVaultListener(Function(Map<String, dynamic> data) callback) {
    if (!_vaultCallbacks.contains(callback)) {
      _vaultCallbacks.add(callback);
    }
  }

  static void removeVaultListener(Function(Map<String, dynamic> data) callback) {
    _vaultCallbacks.remove(callback);
  }

  static RealtimeChannel _ensureChannel(String spaceId) {
    if (_channel != null && _currentSpaceId == spaceId) {
      return _channel!;
    }

    if (_channel != null) {
      try {
        _client?.removeChannel(_channel!);
      } catch (_) {}
      _channel = null;
    }

    _currentSpaceId = spaceId;
    final ch = _client!.channel(
      'stage_space_$spaceId',
      opts: const RealtimeChannelConfig(ack: false, self: false),
    );

    ch.onBroadcast(
      event: 'PULSE',
      callback: (payload) => _onPulse?.call(payload),
    );

    ch.onBroadcast(
      event: 'HEARTBEAT_PULSE',
      callback: (payload) => _onHeartbeatPulse?.call(payload),
    );

    ch.onBroadcast(
      event: 'MOOD_UPDATE',
      callback: (payload) => _onMood?.call(payload),
    );

    ch.onBroadcast(
      event: 'TOUCH_PAD_EVENT',
      callback: (payload) => _onTouchPad?.call(payload),
    );

    ch.onBroadcast(
      event: 'LOCATION_UPDATE',
      callback: (payload) {
        for (final cb in List<Function(Map<String, dynamic> data)>.from(_locationCallbacks)) {
          try {
            cb(payload);
          } catch (_) {}
        }
      },
    );

    ch.onBroadcast(
      event: 'VAULTS_UPDATE',
      callback: (payload) {
        for (final cb in List<Function(Map<String, dynamic> data)>.from(_vaultCallbacks)) {
          try {
            cb(payload);
          } catch (_) {}
        }
      },
    );

    ch.onBroadcast(
      event: 'DRAW_STROKE',
      callback: (payload) => _onDrawStroke?.call(payload),
    );

    ch.onBroadcast(
      event: 'CLEAR_DRAWING',
      callback: (payload) => _onClearDrawing?.call(payload),
    );

    ch.onBroadcast(
      event: 'SYNC_DRAWING',
      callback: (payload) => _onSyncDrawing?.call(payload),
    );

    ch.onBroadcast(
      event: 'TOUCH_COUNT_SYNC',
      callback: (payload) => _onTouchCountSync?.call(payload),
    );

    ch.onBroadcast(
      event: 'DAILY_PROMPT_UPDATE',
      callback: (payload) => _onDailyPrompt?.call(payload),
    );

    ch.onBroadcast(
      event: 'PINNED_NOTE_CHANGED',
      callback: (payload) => _onPinnedNote?.call(payload),
    );

    ch.onBroadcast(
      event: 'LISTEN_INVITE',
      callback: (payload) => _onListenInvite?.call(payload),
    );

    ch.onBroadcast(
      event: 'PLAYROOM_INVITE',
      callback: (payload) => _onPlayroomInvite?.call(payload),
    );

    ch.onBroadcast(
      event: 'THEME_UPDATE',
      callback: (payload) => _onThemeUpdate?.call(payload),
    );

    ch.onBroadcast(
      event: 'GENTLE_MODE_UPDATE',
      callback: (payload) => _onGentleMode?.call(payload),
    );

    ch.onBroadcast(
      event: 'PLAYLISTS_UPDATE',
      callback: (payload) => _onPlaylistsUpdate?.call(payload),
    );

    ch.onBroadcast(
      event: 'MUSIC_UPDATE',
      callback: (payload) => _onMusicUpdate?.call(payload),
    );

    ch.onBroadcast(
      event: 'MUSIC_PLAYBACK',
      callback: (payload) => _onMusicPlayback?.call(payload),
    );

    ch.onBroadcast(
      event: 'PROFILE_UPDATE',
      callback: (payload) => _onProfileUpdate?.call(payload),
    );

    ch.onBroadcast(
      event: 'BUCKET_LIST_UPDATE',
      callback: (payload) => _onBucketListUpdate?.call(payload),
    );

    ch.onBroadcast(
      event: 'BATTERY_STATUS',
      callback: (payload) => _onBatteryStatus?.call(payload),
    );

    ch.onBroadcast(
      event: 'DEVICE_TELEMETRY',
      callback: (payload) => _onDeviceTelemetry?.call(payload),
    );

    ch.onBroadcast(
      event: 'REQUEST_TELEMETRY',
      callback: (payload) => _onRequestTelemetry?.call(payload),
    );

    ch.onBroadcast(
      event: 'SECRET_WHISPER',
      callback: (payload) => _onSecretWhisper?.call(payload),
    );

    ch.onBroadcast(
      event: 'GEOFENCE_EVENT',
      callback: (payload) => _onGeofenceEvent?.call(payload),
    );

    int retryAttempt = 0;
    ch.subscribe((status, [error]) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        retryAttempt = 0;
        return;
      }
      if (status == RealtimeSubscribeStatus.channelError || status == RealtimeSubscribeStatus.closed) {
        if (retryAttempt >= 5) return;
        final delaySec = (2 << retryAttempt).clamp(2, 30);
        retryAttempt++;
        Future.delayed(Duration(seconds: delaySec), () {
          if (_currentSpaceId == spaceId && _channel == ch) {
            try {
              ch.subscribe();
            } catch (_) {}
          }
        });
      }
    });

    _channel = ch;
    return ch;
  }

  static void subscribeToSpaceEvents(
    String spaceId, {
    required Function(Map<String, dynamic> data) onPulse,
    Function(Map<String, dynamic> data)? onHeartbeatPulse,
    required Function(Map<String, dynamic> data) onMood,
    required Function(Map<String, dynamic> data) onTouchPad,
    Function(Map<String, dynamic> data)? onDrawStroke,
    Function(Map<String, dynamic> data)? onSyncDrawing,
    Function(Map<String, dynamic> data)? onClearDrawing,
    Function(Map<String, dynamic> data)? onTouchCountSync,
    Function(Map<String, dynamic> data)? onDailyPrompt,
    Function(Map<String, dynamic> data)? onPinnedNote,
    Function(Map<String, dynamic> data)? onListenInvite,
    Function(Map<String, dynamic> data)? onGentleMode,
  }) {
    if (_client == null || spaceId.isEmpty) return;

    _onPulse = onPulse;
    _onHeartbeatPulse = onHeartbeatPulse;
    _onMood = onMood;
    _onTouchPad = onTouchPad;
    _onDrawStroke = onDrawStroke;
    _onSyncDrawing = onSyncDrawing;
    _onClearDrawing = onClearDrawing;
    _onTouchCountSync = onTouchCountSync;
    _onDailyPrompt = onDailyPrompt;
    _onPinnedNote = onPinnedNote;
    _onListenInvite = onListenInvite;
    _onGentleMode = onGentleMode;

    try {
      _ensureChannel(spaceId);
    } catch (_) {}
  }

  static Future<void> broadcastEvent({
    required String spaceId,
    required String eventType,
    required Map<String, dynamic> payload,
  }) async {
    if (_client == null || spaceId.isEmpty) return;
    try {
      final ch = _ensureChannel(spaceId);
      await ch.sendBroadcastMessage(
        event: eventType,
        payload: payload,
      );
    } catch (_) {}
  }

  // App Content Upsert
  static Future<bool> upsertAppContent(String id, Map<String, dynamic> content) async {
    if (_client == null) return false;
    try {
      final nowIso = DateTime.now().toIso8601String();
      await _client!.from('app_content').upsert({
        'id': id,
        'content': content,
        'updated_at': nowIso,
      });
      return true;
    } catch (e) {
      await DeviceStatusService.recordSyncError('upsertAppContent($id)', e.toString());
      return false;
    }
  }

  // App Content Retrieval (Map payloads)
  static Future<Map<String, dynamic>?> getAppContent(String id) async {
    if (_client == null) return null;
    try {
      final res = await _client!
          .from('app_content')
          .select('content')
          .eq('id', id)
          .maybeSingle();
      if (res != null && res['content'] is Map) {
        return Map<String, dynamic>.from(res['content'] as Map);
      }
    } catch (e) {
      await DeviceStatusService.recordSyncError('getAppContent($id)', e.toString());
    }
    return null;
  }

  // App Content Retrieval (List payloads)
  static Future<List<dynamic>?> getAppContentList(String id) async {
    if (_client == null) return null;
    try {
      final res = await _client!
          .from('app_content')
          .select('content')
          .eq('id', id)
          .maybeSingle();
      if (res != null && res['content'] is List) {
        return List<dynamic>.from(res['content'] as List);
      }
    } catch (e) {
      await DeviceStatusService.recordSyncError('getAppContentList($id)', e.toString());
    }
    return null;
  }

  // Prefix Retrieval for time-series rows (e.g. daily_summary_... or journey_trail_...)
  static Future<List<Map<String, dynamic>>> getAppContentByPrefix(
    String prefix, {
    int limit = 40,
  }) async {
    if (_client == null || prefix.isEmpty) return const [];
    try {
      final rows = await _client!
          .from('app_content')
          .select('id, content, updated_at')
          .like('id', '$prefix%')
          .order('id', ascending: false)
          .limit(limit);
      final out = <Map<String, dynamic>>[];
      for (final raw in (rows as List)) {
        if (raw is Map && raw['content'] is Map) {
          final map = Map<String, dynamic>.from(raw['content'] as Map);
          map['_docId'] = raw['id']?.toString() ?? '';
          out.add(map);
        }
      }
      return out;
    } catch (e) {
      await DeviceStatusService.recordSyncError('getAppContentByPrefix($prefix)', e.toString());
      return const [];
    }
  }
}
