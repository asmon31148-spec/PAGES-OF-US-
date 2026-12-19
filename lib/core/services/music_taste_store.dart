import 'dart:async';
import 'dart:convert';
import 'local_cache_service.dart';

/// Persists podcast resume timestamps and local per-artist taste affinity scores
/// outside AudioProvider so playback state stays focused and lean.
class MusicTasteStore {
  static const String _tasteKey = 'taste_artist_scores_v1';
  static const String _podcastPrefix = 'podcast_pos_';

  static int getSavedPodcastPositionSec(String songId, int durationSeconds) {
    if (durationSeconds < 600) return 0;
    final saved = LocalCacheService.prefs.getInt('$_podcastPrefix$songId') ?? 0;
    if (saved > 10 && (durationSeconds <= 0 || saved < durationSeconds - 15)) {
      return saved;
    }
    return 0;
  }

  static void savePodcastPosition(String songId, int posSeconds) {
    LocalCacheService.prefs.setInt('$_podcastPrefix$songId', posSeconds);
  }

  static void clearPodcastPosition(String songId) {
    LocalCacheService.prefs.remove('$_podcastPrefix$songId');
  }

  static void recordArtistTaste(String artist, int delta) {
    final clean = artist.split(',').first.trim();
    if (clean.isEmpty ||
        clean.toLowerCase().contains('youtube') ||
        clean.toLowerCase().contains('sanctuary')) {
      return;
    }
    try {
      final raw = LocalCacheService.prefs.getString(_tasteKey);
      final Map<String, dynamic> scores = (raw != null && raw.isNotEmpty)
          ? Map<String, dynamic>.from(jsonDecode(raw) as Map)
          : {};
      final cur = (scores[clean] as num?)?.toInt() ?? 0;
      scores[clean] = (cur + delta).clamp(-5, 20);
      unawaited(LocalCacheService.prefs.setString(_tasteKey, jsonEncode(scores)));
    } catch (_) {}
  }

  static String? topTasteArtist() {
    try {
      final raw = LocalCacheService.prefs.getString(_tasteKey);
      if (raw == null || raw.isEmpty) return null;
      final scores = jsonDecode(raw) as Map;
      String? best;
      int bestVal = 0;
      for (final e in scores.entries) {
        final v = (e.value as num?)?.toInt() ?? 0;
        if (v > bestVal) {
          bestVal = v;
          best = e.key.toString();
        }
      }
      return best;
    } catch (_) {
      return null;
    }
  }
}
