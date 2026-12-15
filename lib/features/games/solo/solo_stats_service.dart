import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:games_core/games_core.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum PlayroomGraphicsQuality {
  auto,
  high,
  batterySaver,
}

class SoloRecord {
  final int wins;
  final int losses;
  final int draws;
  final int bestScore;

  const SoloRecord({
    this.wins = 0,
    this.losses = 0,
    this.draws = 0,
    this.bestScore = 0,
  });

  int get totalPlayed => wins + losses + draws;

  Map<String, dynamic> toJson() => {
        'wins': wins,
        'losses': losses,
        'draws': draws,
        'bestScore': bestScore,
      };

  factory SoloRecord.fromJson(Map<String, dynamic> json) => SoloRecord(
        wins: (json['wins'] as num?)?.toInt() ?? 0,
        losses: (json['losses'] as num?)?.toInt() ?? 0,
        draws: (json['draws'] as num?)?.toInt() ?? 0,
        bestScore: (json['bestScore'] as num?)?.toInt() ?? 0,
      );
}

/// Separate local persistence for Playroom Solo mode and visual quality preferences.
/// Never writes to Firebase RTDB or mixes with partner league statistics.
class SoloStatsService {
  static const _recordsKey = 'playroom_solo_records_v1';
  static const _qualityKey = 'playroom_graphics_quality_v1';
  static const _reducedMotionKey = 'playroom_reduced_motion_v1';
  static const _soundKey = 'playroom_sound_enabled_v1';

  static final ValueNotifier<PlayroomGraphicsQuality> graphicsQuality =
      ValueNotifier<PlayroomGraphicsQuality>(PlayroomGraphicsQuality.auto);
  static final ValueNotifier<bool> reducedMotion = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> soundEnabled = ValueNotifier<bool>(true);

  static bool _loaded = false;

  static Future<void> ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    final prefs = await SharedPreferences.getInstance();
    final qStr = prefs.getString(_qualityKey);
    graphicsQuality.value = PlayroomGraphicsQuality.values.firstWhere(
      (e) => e.name == qStr,
      orElse: () => PlayroomGraphicsQuality.auto,
    );
    reducedMotion.value = prefs.getBool(_reducedMotionKey) ?? false;
    soundEnabled.value = prefs.getBool(_soundKey) ?? true;
  }

  static Future<void> setSoundEnabled(bool value) async {
    soundEnabled.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundKey, value);
  }

  static void playSfx() {
    if (soundEnabled.value) {
      SystemSound.play(SystemSoundType.click);
    }
  }

  static Future<void> setGraphicsQuality(PlayroomGraphicsQuality quality) async {
    graphicsQuality.value = quality;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_qualityKey, quality.name);
  }

  static Future<void> setReducedMotion(bool value) async {
    reducedMotion.value = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_reducedMotionKey, value);
  }

  static String _bucketKey(String gameId, BotDifficulty difficulty) =>
      '${gameId}_${difficulty.name}';

  static Future<SoloRecord> getRecord(
    String gameId,
    BotDifficulty difficulty,
  ) async {
    final all = await _loadAllRecords();
    return all[_bucketKey(gameId, difficulty)] ?? const SoloRecord();
  }

  static Future<Map<String, SoloRecord>> _loadAllRecords() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_recordsKey);
    if (raw == null || raw.isEmpty) return {};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map(
        (k, v) => MapEntry(k, SoloRecord.fromJson(Map<String, dynamic>.from(v as Map))),
      );
    } catch (_) {
      return {};
    }
  }

  static Future<void> recordMatch({
    required String gameId,
    required BotDifficulty difficulty,
    required bool? won, // true = win, false = loss, null = draw
    required int score,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final all = await _loadAllRecords();
    final key = _bucketKey(gameId, difficulty);
    final prev = all[key] ?? const SoloRecord();
    final next = SoloRecord(
      wins: prev.wins + (won == true ? 1 : 0),
      losses: prev.losses + (won == false ? 1 : 0),
      draws: prev.draws + (won == null ? 1 : 0),
      bestScore: score > prev.bestScore ? score : prev.bestScore,
    );
    all[key] = next;
    await prefs.setString(
      _recordsKey,
      jsonEncode(all.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }
}
