import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

class AudioCacheService {
  static final Map<String, String> _memoryCache = {};
  static bool _isCleaning = false;
  static final Set<String> _prefetchingUrls = {};

  // 150 MB total cache ceiling, purges down to 105 MB on breach (keeps ~20-30 songs instant)
  static const int maxCacheBytes = 150 * 1024 * 1024;
  static const int targetCacheBytes = 105 * 1024 * 1024;

  /// Returns whether the given audio URL is already stored on local device disk.
  static Future<bool> isCached(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return false;
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      return true;
    }

    if (_memoryCache.containsKey(cleanUrl)) {
      final cachedPath = _memoryCache[cleanUrl]!;
      if (File(cachedPath).existsSync()) return true;
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/audio_cache');
      if (!cacheDir.existsSync()) return false;

      final filename = _generateFilename(cleanUrl);
      final file = File('${cacheDir.path}/$filename');
      return file.existsSync() && file.lengthSync() > 512;
    } catch (_) {
      return false;
    }
  }

  /// Removes a corrupted or unplayable cached audio file so playback falls back cleanly.
  static Future<void> deleteCached(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return;
    final memPath = _memoryCache.remove(cleanUrl);
    if (memPath != null) {
      try {
        final f = File(memPath);
        if (f.existsSync()) await f.delete();
      } catch (_) {}
    }
    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/audio_cache');
      final file = File('${cacheDir.path}/${_generateFilename(cleanUrl)}');
      if (file.existsSync()) {
        await file.delete();
      }
    } catch (_) {}
  }

  /// Returns a local cached file path for the given audio URL.
  /// If not yet cached, downloads it to the app's cache directory and returns the local path.
  /// Gracefully falls back to the original remote URL on network/disk error.
  static Future<String> getCachedAudioPath(String url) async {
    final cleanUrl = url.trim();
    if (cleanUrl.isEmpty) return cleanUrl;

    // Already a local device file or asset
    if (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://')) {
      return cleanUrl.replaceFirst('file://', '');
    }

    // Check fast in-memory cache
    if (_memoryCache.containsKey(cleanUrl)) {
      final cachedPath = _memoryCache[cleanUrl]!;
      final file = File(cachedPath);
      if (file.existsSync() && file.lengthSync() > 512) {
        return cachedPath;
      }
      _memoryCache.remove(cleanUrl);
    }

    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/audio_cache');
      if (!cacheDir.existsSync()) {
        cacheDir.createSync(recursive: true);
      }

      final filename = _generateFilename(cleanUrl);
      final file = File('${cacheDir.path}/$filename');

      if (file.existsSync() && file.lengthSync() > 512) {
        _memoryCache[cleanUrl] = file.path;
        return file.path;
      }

      // Download and save atomically via .tmp -> rename so partial writes never corrupt audio
      final response = await http
          .get(Uri.parse(cleanUrl))
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 200 && response.bodyBytes.length > 512) {
        final tmpFile = File('${file.path}.tmp');
        await tmpFile.writeAsBytes(response.bodyBytes, flush: true);
        await tmpFile.rename(file.path);
        _memoryCache[cleanUrl] = file.path;

        // Background LRU cleanup check if storage exceeded
        _checkAndCleanCache(cacheDir);

        return file.path;
      }
    } catch (e) {
      debugPrint('AudioCacheService getCachedAudioPath error: $e');
    }

    // Safe fallback to original remote URL if caching fails
    return cleanUrl;
  }

  /// Silently pre-fetches a list of voice audio URLs in the background without blocking UI
  static void prefetchList(List<String> urls) {
    if (urls.isEmpty) return;

    Future.microtask(() async {
      for (final rawUrl in urls) {
        final cleanUrl = rawUrl.trim();
        if (cleanUrl.isEmpty ||
            (!cleanUrl.startsWith('http://') && !cleanUrl.startsWith('https://'))) {
          continue;
        }

        if (_prefetchingUrls.contains(cleanUrl) || _memoryCache.containsKey(cleanUrl)) {
          continue;
        }

        try {
          _prefetchingUrls.add(cleanUrl);
          await getCachedAudioPath(cleanUrl);
        } catch (_) {
        } finally {
          _prefetchingUrls.remove(cleanUrl);
        }
      }
    });
  }

  static int _stableHash(String input) {
    var hash = 0x811c9dc5;
    for (final unit in input.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    return hash;
  }

  /// Checks if a music track is already pre-cached on disk by its stable [trackId].
  static Future<String?> getLocalSongCacheIfPresent(String trackId) async {
    final cleanId = trackId.trim();
    if (cleanId.isEmpty) return null;
    try {
      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/audio_cache/song_${_stableHash(cleanId)}.m4a');
      if (await file.exists() && await file.length() > 4096) {
        return file.path;
      }
    } catch (_) {}
    return null;
  }

  /// Pre-caches a resolved song stream (up to 20 MB) atomically so next-track playback is instant.
  static Future<void> cacheSongById(String trackId, String streamUrl) async {
    final cleanId = trackId.trim();
    final cleanUrl = streamUrl.trim();
    if (cleanId.isEmpty || !cleanUrl.startsWith('http')) return;
    if (_prefetchingUrls.contains(cleanId)) return;
    _prefetchingUrls.add(cleanId);
    try {
      final tempDir = await getTemporaryDirectory();
      final cacheDir = Directory('${tempDir.path}/audio_cache');
      if (!await cacheDir.exists()) {
        await cacheDir.create(recursive: true);
      }
      final file = File('${cacheDir.path}/song_${_stableHash(cleanId)}.m4a');
      if (await file.exists() && await file.length() > 4096) return;

      final response = await http
          .get(Uri.parse(cleanUrl))
          .timeout(const Duration(seconds: 18));
      if (response.statusCode == 200 &&
          response.bodyBytes.length > 4096 &&
          response.bodyBytes.length <= 20 * 1024 * 1024) {
        final tmpFile = File('${file.path}.tmp');
        await tmpFile.writeAsBytes(response.bodyBytes, flush: true);
        await tmpFile.rename(file.path);
        _checkAndCleanCache(cacheDir);
      }
    } catch (_) {
    } finally {
      _prefetchingUrls.remove(cleanId);
    }
  }

  static String _generateFilename(String url) {
    final path = (Uri.tryParse(url)?.path ?? url).toLowerCase();
    final h = _stableHash(url);
    for (final ext in const ['.m4a', '.aac', '.mp3', '.wav', '.ogg', '.webm']) {
      if (path.endsWith(ext)) {
        return '$h$ext';
      }
    }
    return '$h.m4a';
  }

  /// Least-Recently-Used (LRU) automatic storage maintenance
  static Future<void> _checkAndCleanCache(Directory cacheDir) async {
    if (_isCleaning) return;
    _isCleaning = true;

    try {
      if (!cacheDir.existsSync()) return;

      final files = cacheDir.listSync().whereType<File>().toList();
      int totalBytes = 0;
      for (final f in files) {
        try {
          totalBytes += f.lengthSync();
        } catch (_) {}
      }

      if (totalBytes > maxCacheBytes) {
        // Sort files by oldest modified time first
        files.sort((a, b) {
          try {
            return a.lastModifiedSync().compareTo(b.lastModifiedSync());
          } catch (_) {
            return 0;
          }
        });

        int currentBytes = totalBytes;
        for (final f in files) {
          if (currentBytes <= targetCacheBytes) break;
          try {
            final sz = f.lengthSync();
            f.deleteSync();
            currentBytes -= sz;
          } catch (_) {}
        }
      }
    } catch (_) {
    } finally {
      _isCleaning = false;
    }
  }
}
