import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../constants/app_constants.dart';

/// Represents a song result from YouTube Music / Sanctuary Music
class YoutubeTrack {
  final String id;
  final String title;
  final String artist;
  final int durationSeconds;
  final String thumbnailUrl;
  final String? audioStreamUrl;
  final bool isDownloaded;
  final String? localFilePath;

  const YoutubeTrack({
    required this.id,
    required this.title,
    required this.artist,
    required this.durationSeconds,
    required this.thumbnailUrl,
    this.audioStreamUrl,
    this.isDownloaded = false,
    this.localFilePath,
  });

  String get durationFormatted {
    if (durationSeconds <= 0) return '';
    final m = durationSeconds ~/ 60;
    final s = durationSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  YoutubeTrack copyWith({
    String? id,
    String? title,
    String? artist,
    int? durationSeconds,
    String? thumbnailUrl,
    String? audioStreamUrl,
    bool? isDownloaded,
    String? localFilePath,
  }) {
    return YoutubeTrack(
      id: id ?? this.id,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      durationSeconds: durationSeconds ?? this.durationSeconds,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      audioStreamUrl: audioStreamUrl ?? this.audioStreamUrl,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      localFilePath: localFilePath ?? this.localFilePath,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'artist': artist,
      'durationSeconds': durationSeconds,
      'thumbnailUrl': thumbnailUrl,
      'audioStreamUrl': audioStreamUrl,
      'isDownloaded': isDownloaded,
      'localFilePath': localFilePath,
    };
  }

  factory YoutubeTrack.fromJson(Map<String, dynamic> json) {
    return YoutubeTrack(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? 'Unknown Title',
      artist: json['artist'] as String? ?? 'Unknown Artist',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 180,
      thumbnailUrl: json['thumbnailUrl'] as String? ?? '',
      audioStreamUrl: json['audioStreamUrl'] as String?,
      isDownloaded: json['isDownloaded'] as bool? ?? false,
      localFilePath: json['localFilePath'] as String?,
    );
  }
}

/// Pure Dart DES ECB Decryptor (Zero dependencies, 100% platform-agnostic)
class _DesEcb {
  static const List<int> _ip = [
    58, 50, 42, 34, 26, 18, 10, 2,
    60, 52, 44, 36, 28, 20, 12, 4,
    62, 54, 46, 38, 30, 22, 14, 6,
    64, 56, 48, 40, 32, 24, 16, 8,
    57, 49, 41, 33, 25, 17, 9, 1,
    59, 51, 43, 35, 27, 19, 11, 3,
    61, 53, 45, 37, 29, 21, 13, 5,
    63, 55, 47, 39, 31, 23, 15, 7,
  ];

  static const List<int> _fp = [
    40, 8, 48, 16, 56, 24, 64, 32,
    39, 7, 47, 15, 55, 23, 63, 31,
    38, 6, 46, 14, 54, 22, 62, 30,
    37, 5, 45, 13, 53, 21, 61, 29,
    36, 4, 44, 12, 52, 20, 60, 28,
    35, 3, 43, 11, 51, 19, 59, 27,
    34, 2, 42, 10, 50, 18, 58, 26,
    33, 1, 41, 9, 49, 17, 57, 25,
  ];

  static const List<int> _pc1 = [
    57, 49, 41, 33, 25, 17, 9,
    1, 58, 50, 42, 34, 26, 18,
    10, 2, 59, 51, 43, 35, 27,
    19, 11, 3, 60, 52, 44, 36,
    63, 55, 47, 39, 31, 23, 15,
    7, 62, 54, 46, 38, 30, 22,
    14, 6, 61, 53, 45, 37, 29,
    21, 13, 5, 28, 20, 12, 4,
  ];

  static const List<int> _pc2 = [
    14, 17, 11, 24, 1, 5,
    3, 28, 15, 6, 21, 10,
    23, 19, 12, 4, 26, 8,
    16, 7, 27, 20, 13, 2,
    41, 52, 31, 37, 47, 55,
    30, 40, 51, 45, 33, 48,
    44, 49, 39, 56, 34, 53,
    46, 42, 50, 36, 29, 32,
  ];

  static const List<int> _shifts = [1, 1, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1];

  static const List<int> _e = [
    32, 1, 2, 3, 4, 5,
    4, 5, 6, 7, 8, 9,
    8, 9, 10, 11, 12, 13,
    12, 13, 14, 15, 16, 17,
    16, 17, 18, 19, 20, 21,
    20, 21, 22, 23, 24, 25,
    24, 25, 26, 27, 28, 29,
    28, 29, 30, 31, 32, 1,
  ];

  static const List<List<List<int>>> _s = [
    [
      [14, 4, 13, 1, 2, 15, 11, 8, 3, 10, 6, 12, 5, 9, 0, 7],
      [0, 15, 7, 4, 14, 2, 13, 1, 10, 6, 12, 11, 9, 5, 3, 8],
      [4, 1, 14, 8, 13, 6, 2, 11, 15, 12, 9, 7, 3, 10, 5, 0],
      [15, 12, 8, 2, 4, 9, 1, 7, 5, 11, 3, 14, 10, 0, 6, 13],
    ],
    [
      [15, 1, 8, 14, 6, 11, 3, 4, 9, 7, 2, 13, 12, 0, 5, 10],
      [3, 13, 4, 7, 15, 2, 8, 14, 12, 0, 1, 10, 6, 9, 11, 5],
      [0, 14, 7, 11, 10, 4, 13, 1, 5, 8, 12, 6, 9, 3, 2, 15],
      [13, 8, 10, 1, 3, 15, 4, 2, 11, 6, 7, 12, 0, 5, 14, 9],
    ],
    [
      [10, 0, 9, 14, 6, 3, 15, 5, 1, 13, 12, 7, 11, 4, 2, 8],
      [13, 7, 0, 9, 3, 4, 6, 10, 2, 8, 5, 14, 12, 11, 15, 1],
      [13, 6, 4, 9, 8, 15, 3, 0, 11, 1, 2, 12, 5, 10, 14, 7],
      [1, 10, 13, 0, 6, 9, 8, 7, 4, 15, 14, 3, 11, 5, 2, 12],
    ],
    [
      [7, 13, 14, 3, 0, 6, 9, 10, 1, 2, 8, 5, 11, 12, 4, 15],
      [13, 8, 11, 5, 6, 15, 0, 3, 4, 7, 2, 12, 1, 10, 14, 9],
      [10, 6, 9, 0, 12, 11, 7, 13, 15, 1, 3, 14, 5, 2, 8, 4],
      [3, 15, 0, 6, 10, 1, 13, 8, 9, 4, 5, 11, 12, 7, 2, 14],
    ],
    [
      [2, 12, 4, 1, 7, 10, 11, 6, 8, 5, 3, 15, 13, 0, 14, 9],
      [14, 11, 2, 12, 4, 7, 13, 1, 5, 0, 15, 10, 3, 9, 8, 6],
      [4, 2, 1, 11, 10, 13, 7, 8, 15, 9, 12, 5, 6, 3, 0, 14],
      [11, 8, 12, 7, 1, 14, 2, 13, 6, 15, 0, 9, 10, 4, 5, 3],
    ],
    [
      [12, 1, 10, 15, 9, 2, 6, 8, 0, 13, 3, 4, 14, 7, 5, 11],
      [10, 15, 4, 2, 7, 12, 9, 5, 6, 1, 13, 14, 0, 11, 3, 8],
      [9, 14, 15, 5, 2, 8, 12, 3, 7, 0, 4, 10, 1, 13, 11, 6],
      [4, 3, 2, 12, 9, 5, 15, 10, 11, 14, 1, 7, 6, 0, 8, 13],
    ],
    [
      [4, 11, 2, 14, 15, 0, 8, 13, 3, 12, 9, 7, 5, 10, 6, 1],
      [13, 0, 11, 7, 4, 9, 1, 10, 14, 3, 5, 12, 2, 15, 8, 6],
      [1, 4, 11, 13, 12, 3, 7, 14, 10, 15, 6, 8, 0, 5, 9, 2],
      [6, 11, 13, 8, 1, 4, 10, 7, 9, 5, 0, 15, 14, 2, 3, 12],
    ],
    [
      [13, 2, 8, 4, 6, 15, 11, 1, 10, 9, 3, 14, 5, 0, 12, 7],
      [1, 15, 13, 8, 10, 3, 7, 4, 12, 5, 6, 11, 0, 14, 9, 2],
      [7, 11, 4, 1, 9, 12, 14, 2, 0, 6, 10, 13, 15, 3, 5, 8],
      [2, 1, 14, 7, 4, 10, 8, 13, 15, 12, 9, 0, 3, 5, 6, 11],
    ],
  ];

  static const List<int> _p = [
    16, 7, 20, 21, 29, 12, 28, 17,
    1, 15, 23, 26, 5, 18, 31, 10,
    2, 8, 24, 14, 32, 27, 3, 9,
    19, 13, 30, 6, 22, 11, 4, 25,
  ];

  static List<int> _bytesToBits(List<int> bytes) {
    final bits = <int>[];
    for (int i = 0; i < bytes.length; i++) {
      for (int b = 7; b >= 0; b--) {
        bits.add((bytes[i] >> b) & 1);
      }
    }
    return bits;
  }

  static List<int> _bitsToBytes(List<int> bits) {
    final bytes = <int>[];
    for (int i = 0; i < bits.length; i += 8) {
      int byte = 0;
      for (int b = 0; b < 8; b++) {
        byte = (byte << 1) | bits[i + b];
      }
      bytes.add(byte);
    }
    return bytes;
  }

  static List<int> _permute(List<int> bits, List<int> table) {
    return List.generate(table.length, (i) => bits[table[i] - 1]);
  }

  static List<List<int>> _generateSubkeys(List<int> keyBytes) {
    final keyBits = _bytesToBits(keyBytes);
    final permutedKey = _permute(keyBits, _pc1);
    var c = permutedKey.sublist(0, 28);
    var d = permutedKey.sublist(28, 56);
    final subkeys = <List<int>>[];

    for (int i = 0; i < 16; i++) {
      final shift = _shifts[i];
      c = [...c.sublist(shift), ...c.sublist(0, shift)];
      d = [...d.sublist(shift), ...d.sublist(0, shift)];
      subkeys.add(_permute([...c, ...d], _pc2));
    }
    return subkeys;
  }

  static List<int> _feistel(List<int> r, List<int> subkey) {
    final expanded = _permute(r, _e);
    final xored = List.generate(48, (i) => expanded[i] ^ subkey[i]);
    final sOutput = <int>[];

    for (int i = 0; i < 8; i++) {
      final block = xored.sublist(i * 6, (i + 1) * 6);
      final row = (block[0] << 1) | block[5];
      final col = (block[1] << 3) | (block[2] << 2) | (block[3] << 1) | block[4];
      final val = _s[i][row][col];
      for (int b = 3; b >= 0; b--) {
        sOutput.add((val >> b) & 1);
      }
    }
    return _permute(sOutput, _p);
  }

  static List<int> _decryptBlock(List<int> blockBytes, List<List<int>> subkeys) {
    final bits = _permute(_bytesToBits(blockBytes), _ip);
    var l = bits.sublist(0, 32);
    var r = bits.sublist(32, 64);

    for (int i = 15; i >= 0; i--) {
      final f = _feistel(r, subkeys[i]);
      final nextL = r;
      final nextR = List.generate(32, (idx) => l[idx] ^ f[idx]);
      l = nextL;
      r = nextR;
    }

    final preOutput = [...r, ...l];
    return _bitsToBytes(_permute(preOutput, _fp));
  }

  static String decrypt(String base64Encrypted, String keyUtf8) {
    try {
      final cipherBytes = base64.decode(base64Encrypted);
      final keyBytes = utf8.encode(keyUtf8);
      final subkeys = _generateSubkeys(keyBytes);
      final decryptedBytes = <int>[];

      for (int i = 0; i < cipherBytes.length; i += 8) {
        if (i + 8 <= cipherBytes.length) {
          final block = cipherBytes.sublist(i, i + 8);
          decryptedBytes.addAll(_decryptBlock(block, subkeys));
        }
      }

      if (decryptedBytes.isEmpty) return '';

      // PKCS7 Unpadding
      final pad = decryptedBytes.last;
      int length = decryptedBytes.length;
      if (pad > 0 && pad <= 8 && length >= pad) {
        bool validPad = true;
        for (int p = length - pad; p < length; p++) {
          if (decryptedBytes[p] != pad) {
            validPad = false;
            break;
          }
        }
        if (validPad) {
          length -= pad;
        }
      }

      return utf8.decode(decryptedBytes.sublist(0, length));
    } catch (e) {
      debugPrint('[DesEcb] Decryption error: $e');
      return '';
    }
  }
}

/// Core Music Streaming & Discovery Service (High-Speed Sanctuary Engine)
class YoutubeMusicService {
  static final YoutubeMusicService instance = YoutubeMusicService._();
  YoutubeMusicService._();

  YoutubeExplode? _yt;
  YoutubeExplode get _client => _yt ??= YoutubeExplode();

  // In-memory cache for audio stream URLs (valid across session)
  final Map<String, String> _streamCache = {};
  final Map<String, DateTime> _streamCacheTime = {};
  final Map<String, ({String url, String ua})> _audioProxyTargets = {};
  HttpServer? _audioProxyServer;
  int? _audioProxyPort;
  final HttpClient _audioProxyClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 10)
    ..maxConnectionsPerHost = 6;
  List<String>? _cachedInvidiousHosts;
  DateTime? _cachedInvidiousAt;
  String? _lastWorkingInvidiousHost;

  Future<int?> _ensureAudioProxyServer() async {
    if (_audioProxyServer != null && _audioProxyPort != null) {
      return _audioProxyPort;
    }
    try {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      _audioProxyServer = server;
      _audioProxyPort = server.port;
      server.listen(_handleAudioProxyRequest);
      return _audioProxyPort;
    } catch (e) {
      debugPrint('[YoutubeMusicService] Audio proxy bind failed: $e');
      return null;
    }
  }

  Future<void> _handleAudioProxyRequest(HttpRequest req) async {
    final id = req.uri.queryParameters['id'];
    final target = id != null ? _audioProxyTargets[id] : null;
    if (target == null) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    try {
      final upstreamReq = req.method == 'HEAD'
          ? await _audioProxyClient.headUrl(Uri.parse(target.url))
          : await _audioProxyClient.getUrl(Uri.parse(target.url));
      upstreamReq.followRedirects = true;
      upstreamReq.maxRedirects = 5;
      upstreamReq.headers.set('User-Agent', target.ua);
      upstreamReq.headers.set('Accept', '*/*');
      final rangeHeader = req.headers.value(HttpHeaders.rangeHeader);
      if (rangeHeader != null && rangeHeader.isNotEmpty) {
        upstreamReq.headers.set(HttpHeaders.rangeHeader, rangeHeader);
      }
      final upstreamRes = await upstreamReq.close().timeout(const Duration(seconds: 10));
      req.response.statusCode = upstreamRes.statusCode;
      req.response.headers.set(HttpHeaders.acceptRangesHeader, 'bytes');
      final contentType = upstreamRes.headers.value(HttpHeaders.contentTypeHeader);
      if (contentType != null) {
        req.response.headers.set(HttpHeaders.contentTypeHeader, contentType);
      }
      final contentLen = upstreamRes.headers.value(HttpHeaders.contentLengthHeader);
      if (contentLen != null) {
        req.response.headers.set(HttpHeaders.contentLengthHeader, contentLen);
      }
      final contentRange = upstreamRes.headers.value(HttpHeaders.contentRangeHeader);
      if (contentRange != null) {
        req.response.headers.set(HttpHeaders.contentRangeHeader, contentRange);
      }
      if (req.method != 'HEAD') {
        await req.response.addStream(upstreamRes);
      }
      await req.response.close();
    } catch (_) {
      try {
        req.response.statusCode = HttpStatus.badGateway;
        await req.response.close();
      } catch (_) {}
    }
  }

  Future<String> _wrapWithLocalAudioProxy(String trackId, String rawUrl, String ua) async {
    if (!rawUrl.contains('googlevideo.com')) return rawUrl;
    final port = await _ensureAudioProxyServer();
    if (port == null) return rawUrl;
    if (_audioProxyTargets.length >= 48 && !_audioProxyTargets.containsKey(trackId)) {
      _audioProxyTargets.remove(_audioProxyTargets.keys.first);
    }
    _audioProxyTargets[trackId] = (url: rawUrl, ua: ua);
    return 'http://127.0.0.1:$port/audio?id=${Uri.encodeQueryComponent(trackId)}';
  }

  void _cacheResolvedStream(String trackId, String url) {
    if (_streamCache.length >= 64 && !_streamCache.containsKey(trackId)) {
      final oldest = _streamCache.keys.first;
      _streamCache.remove(oldest);
      _streamCacheTime.remove(oldest);
    }
    _streamCache[trackId] = url;
    _streamCacheTime[trackId] = DateTime.now();
  }

  static const List<String> _fallbackInvidiousHosts = [
    'https://yt.chocolatemoo53.com',
    'https://inv.nadeko.net',
    'https://invidious.nerdvpn.de',
    'https://yewtu.be',
  ];

  static const List<String> _pipedAudioHosts = [
    'https://pipedapi.kavin.rocks',
    'https://api.piped.private.coffee',
    'https://pipedapi.adminforge.de',
  ];

  /// Checks whether an audio stream URL is active and unexpired
  static bool isStreamFresh(String url) {
    if (url.isEmpty || !url.startsWith('http')) return false;
    try {
      final uri = Uri.parse(url);
      if (uri.host == '127.0.0.1') {
        final id = uri.queryParameters['id'];
        final target = id != null ? instance._audioProxyTargets[id] : null;
        if (target == null) return false;
        return isStreamFresh(target.url);
      }
      final expireParam = uri.queryParameters['expire'];
      if (expireParam != null) {
        final expireSec = int.tryParse(expireParam);
        if (expireSec != null) {
          final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
          // Valid only if expiration is more than 3 minutes into the future
          return nowSec < (expireSec - 180);
        }
      }
      // JioSaavn MP4 CDN URLs remain active
      if (url.contains('saavncdn.com') || url.contains('jiosaavn.com')) {
        return true;
      }
      // Unknown Google Video URLs without expire parameter are considered stale
      if (url.contains('googlevideo.com')) {
        return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static String _unescapeHtml(String text) {
    return text
        .replaceAll('&quot;', '"')
        .replaceAll('&#039;', "'")
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&nbsp;', ' ');
  }

  /// Filter out exact duplicates while preserving non-ASCII titles and distinct artists/versions.
  List<YoutubeTrack> _deduplicateTracks(List<YoutubeTrack> tracks) {
    final seenIds = <String>{};
    final seenKeys = <String>{};
    final unique = <YoutubeTrack>[];
    final nonWord = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);

    for (final t in tracks) {
      if (!seenIds.add(t.id)) continue;
      final cleanTitle = t.title
          .toLowerCase()
          .replaceAll(nonWord, ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();
      final primaryArtist = t.artist
          .split(RegExp(r'[,&•]'))
          .first
          .toLowerCase()
          .replaceAll(nonWord, ' ')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim();

      final key = cleanTitle.isEmpty
          ? t.id
          : '$cleanTitle|${primaryArtist.isEmpty ? 'unknown' : primaryArtist}';
      if (seenKeys.add(key)) {
        unique.add(t);
      }
    }
    return unique;
  }

  /// Finds the best matching 320kbps JioSaavn studio track for fallback playback.
  Future<YoutubeTrack?> searchSaavnMatch(String title, String artist) async {
    final cleanTitle = title
        .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleanTitle.isEmpty) return null;
    final cleanArtist = artist
        .replaceAll(RegExp(r'\s*-\s*Topic$', caseSensitive: false), '')
        .split(RegExp(r'[,&]'))
        .first
        .trim();
    final query = cleanArtist.isNotEmpty &&
            !cleanArtist.toLowerCase().contains('youtube')
        ? '$cleanTitle $cleanArtist'
        : cleanTitle;
    try {
      final results = await _searchSaavn(query).timeout(const Duration(seconds: 5));
      if (results.isEmpty) return null;
      final ranked = rankSearchResults(results, query);
      final best = ranked.first;
      if (best.audioStreamUrl != null && best.audioStreamUrl!.isNotEmpty) {
        return best;
      }
    } catch (_) {}
    return null;
  }

  /// Upgrades small thumbnail URLs from YouTube Music / JioSaavn / YouTube to crisp HD covers.
  static String upgradeCoverUrl(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.contains('googleusercontent.com')) {
      return trimmed.replaceFirst(
        RegExp(r'=w\d+-h\d+[^&\s]*|=s\d+[^&\s]*'),
        '=w544-h544-l90-rj',
      );
    }
    if (trimmed.contains('saavncdn.com')) {
      return trimmed
          .replaceAll('150x150', '500x500')
          .replaceAll('50x50', '500x500');
    }
    if (trimmed.contains('i.ytimg.com') || trimmed.contains('ytimg.com')) {
      // hqdefault.jpg & sddefault.jpg are 4:3 with black bars baked into the JPEG pixels.
      // mqdefault.jpg is pure 16:9 with zero black bars and ~3x faster decode.
      return trimmed
          .replaceAll('/default.jpg', '/mqdefault.jpg')
          .replaceAll('/hqdefault.jpg', '/mqdefault.jpg')
          .replaceAll('/sddefault.jpg', '/mqdefault.jpg');
    }
    return trimmed;
  }

  /// Extracts a YouTube 11-character video ID from a pasted YouTube / YT Music / Shorts URL.
  static String? extractYoutubeVideoId(String input) {
    final trimmed = input.trim();
    if (!trimmed.contains('http') && !trimmed.contains('youtu')) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null) return null;
    final host = uri.host.toLowerCase();
    if (host.contains('youtu.be')) {
      final seg = uri.pathSegments.isNotEmpty ? uri.pathSegments.first : '';
      return seg.length == 11 ? seg : null;
    }
    if (host.contains('youtube.com')) {
      final v = uri.queryParameters['v'];
      if (v != null && v.length == 11) return v;
      if (uri.pathSegments.length >= 2 &&
          (uri.pathSegments.first == 'shorts' || uri.pathSegments.first == 'live')) {
        final id = uri.pathSegments[1];
        return id.length == 11 ? id : null;
      }
    }
    return null;
  }

  /// High-speed global audio search:
  /// 1. Direct YouTube/YT Music link resolution
  /// 2. JioSaavn 320kbps + YouTube Music InnerTube + Full YouTube catalog in parallel
  Future<List<YoutubeTrack>> search(String query) async {
    final cleanQuery = query.trim();
    if (cleanQuery.isEmpty) return [];

    // Direct pasted YouTube / YouTube Music link
    final directId = extractYoutubeVideoId(cleanQuery);
    if (directId != null) {
      try {
        final video = await _client.videos.get(directId).timeout(const Duration(seconds: 7));
        return [
          YoutubeTrack(
            id: video.id.value,
            title: video.title,
            artist: video.author,
            durationSeconds: video.duration?.inSeconds ?? 180,
            thumbnailUrl: upgradeCoverUrl(video.thumbnails.highResUrl),
          ),
        ];
      } catch (e) {
        debugPrint('[YoutubeMusicService] Direct link resolve error: $e');
      }
    }

    // Run JioSaavn, YouTube Music InnerTube, and Full YouTube in parallel
    final parallelResults = await Future.wait<List<YoutubeTrack>>([
      _searchSaavn(cleanQuery).catchError((_) => <YoutubeTrack>[]),
      _searchInnerTube(cleanQuery).catchError((_) => <YoutubeTrack>[]),
      _searchYoutubeVideos(cleanQuery).catchError((_) => <YoutubeTrack>[]),
    ]);

    final saavn = parallelResults[0];
    final ytMusic = parallelResults[1];
    final ytFull = parallelResults[2];

    final combined = <YoutubeTrack>[...saavn, ...ytMusic, ...ytFull];
    final deduped = _deduplicateTracks(combined);
    return rankSearchResults(deduped, cleanQuery);
  }

  /// Parses an InnerTube bullet-separated subtitle into `(artist, durationSeconds)`.
  static ({String artist, int durationSeconds}) parseInnerTubeSubtitle(
    String subtitle, {
    String fallbackArtist = 'YouTube Music',
  }) {
    final parts = subtitle
        .split('•')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();

    int durationSec = 0;
    final durRegex = RegExp(r'^(?:\d+:)?\d{1,2}:\d{2}$');
    final viewsRegex = RegExp(r'(views|plays|watching)$', caseSensitive: false);
    final dateRegex = RegExp(
      r'^(?:Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+\d{1,2}(?:,\s*\d{4})?$|^\d+\s+(?:day|week|month|year|hour|minute)s?\s+ago$',
      caseSensitive: false,
    );
    const typeTokens = {
      'song',
      'video',
      'podcast',
      'episode',
      'album',
      'single',
      'ep',
      'live',
    };

    String? bestArtist;
    for (final p in parts) {
      if (durRegex.hasMatch(p)) {
        final segs = p.split(':').map(int.tryParse).toList();
        if (segs.every((s) => s != null)) {
          if (segs.length == 2) {
            durationSec = segs[0]! * 60 + segs[1]!;
          } else if (segs.length == 3) {
            durationSec = segs[0]! * 3600 + segs[1]! * 60 + segs[2]!;
          }
        }
        continue;
      }
      if (typeTokens.contains(p.toLowerCase())) continue;
      if (viewsRegex.hasMatch(p)) continue;
      if (dateRegex.hasMatch(p)) continue;
      bestArtist ??= p;
    }

    return (
      artist: (bestArtist != null && bestArtist.isNotEmpty)
          ? bestArtist
          : fallbackArtist,
      durationSeconds: durationSec,
    );
  }

  /// Ranks merged JioSaavn + YouTube Music + Full YouTube results by query relevance.
  static List<YoutubeTrack> rankSearchResults(
    List<YoutubeTrack> tracks,
    String query,
  ) {
    final qLower = query.trim().toLowerCase();
    final terms = qLower
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toList();
    if (terms.isEmpty) return tracks;

    int score(YoutubeTrack t) {
      final titleL = t.title.toLowerCase();
      final artistL = t.artist.toLowerCase();
      final combinedL = '$titleL $artistL';
      var s = 0;
      if (titleL == qLower) s += 60;
      if (titleL.contains(qLower)) s += 35;

      var matched = 0;
      for (final term in terms) {
        if (titleL.contains(term)) {
          matched++;
          s += 18;
        } else if (artistL.contains(term)) {
          matched++;
          s += 14;
        } else if (combinedL.contains(term)) {
          matched++;
          s += 10;
        }
      }
      if (matched == terms.length) s += 30;
      // Penalize compilation jukeboxes, status clips, or dance covers unless user asked for them
      if (!qLower.contains('jukebox') &&
          !qLower.contains('nonstop') &&
          (titleL.contains('jukebox') || titleL.contains('nonstop'))) {
        s -= 25;
      }
      if (!qLower.contains('dance') && titleL.contains('dance cover')) {
        s -= 18;
      }
      if (!qLower.contains('status') && titleL.contains('whatsapp status')) {
        s -= 25;
      }
      if (!qLower.contains('gaming') && artistL.contains('gaming')) {
        s -= 30;
      }
      if (!qLower.contains('secretly') && !qLower.contains('married') && titleL.contains('secretly')) {
        s -= 28;
      }
      if (!qLower.contains('vs') && (titleL.contains(' vs ') || titleL.contains(' vs.'))) {
        s -= 22;
      }
      if (!qLower.contains('reaction') && !qLower.contains('interview') &&
          (titleL.contains('reaction') || titleL.contains('interview') || titleL.contains('roast'))) {
        s -= 22;
      }
      // Only break ties in favor of instant 320kbps Saavn stream when relevance is high
      if (t.id.startsWith('saavn_') && matched >= (terms.length + 1) ~/ 2) {
        s += 6;
      }
      return s;
    }

    final indexed = tracks.asMap().entries.toList();
    indexed.sort((a, b) {
      final sa = score(a.value);
      final sb = score(b.value);
      if (sb != sa) return sb.compareTo(sa);
      return a.key.compareTo(b.key);
    });
    return indexed.map((e) => e.value).toList();
  }

  /// Searches the full YouTube video catalog (podcasts, mixes, live sessions, covers, etc.)
  Future<List<YoutubeTrack>> _searchYoutubeVideos(String query) async {
    final searchList = await _client.search
        .search(query)
        .timeout(const Duration(seconds: 6));
    final tracks = <YoutubeTrack>[];
    for (final video in searchList.take(10)) {
      tracks.add(
        YoutubeTrack(
          id: video.id.value,
          title: video.title,
          artist: video.author,
          durationSeconds: video.duration?.inSeconds ?? 180,
          thumbnailUrl: upgradeCoverUrl(video.thumbnails.highResUrl),
        ),
      );
    }
    return tracks;
  }

  /// JioSaavn direct catalog search with instant 320kbps URL extraction
  Future<List<YoutubeTrack>> _searchSaavn(String query) async {
    final url = Uri.parse(
      'https://www.jiosaavn.com/api.php?__call=search.getResults&_format=json&_marker=0&cc=in&p=1&n=25&q=${Uri.encodeComponent(query)}',
    );

    final res = await http.get(
      url,
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        'Accept': 'application/json, text/plain, */*',
      },
    ).timeout(const Duration(seconds: 8));

    if (res.statusCode != 200) return [];

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final results = json['results'] as List?;
    if (results == null || results.isEmpty) return [];

    final tracks = <YoutubeTrack>[];

    for (final item in results) {
      if (item is! Map<String, dynamic>) continue;

      final rawId = item['id']?.toString() ?? '';
      if (rawId.isEmpty) continue;
      final trackId = 'saavn_$rawId';

      final title = _unescapeHtml(item['song']?.toString() ?? 'Unknown Title');
      final singers = item['singers']?.toString() ?? '';
      final primaryArtists = item['primary_artists']?.toString() ?? '';
      final artist = _unescapeHtml(singers.isNotEmpty ? singers : (primaryArtists.isNotEmpty ? primaryArtists : 'Sanctuary Music'));

      final durationSec = int.tryParse(item['duration']?.toString() ?? '') ?? 210;

      final rawImage = item['image']?.toString() ?? '';
      final thumb = upgradeCoverUrl(rawImage);

      final encUrl = item['encrypted_media_url']?.toString() ?? '';
      String? streamUrl;
      if (encUrl.isNotEmpty) {
        final decrypted = _DesEcb.decrypt(encUrl, '38346591');
        if (decrypted.isNotEmpty) {
          streamUrl = decrypted.replaceAll('_96.mp4', '_320.mp4').replaceAll('_160.mp4', '_320.mp4');
          _streamCache[trackId] = streamUrl;
          _streamCacheTime[trackId] = DateTime.now();
        }
      }

      tracks.add(
        YoutubeTrack(
          id: trackId,
          title: title,
          artist: artist,
          durationSeconds: durationSec,
          thumbnailUrl: thumb,
          audioStreamUrl: streamUrl,
        ),
      );
    }

    return tracks;
  }

  /// InnerTube WEB_REMIX endpoint implementation
  Future<List<YoutubeTrack>> _searchInnerTube(String query) async {
    final postData = jsonEncode({
      'context': {
        'client': {
          'clientName': 'WEB_REMIX',
          'clientVersion': '1.20231204.01.00',
          'hl': 'en',
          'gl': 'US',
        }
      },
      'query': query,
    });

    final res = await http.post(
      Uri.parse('https://music.youtube.com/youtubei/v1/search'),
      headers: {
        'Content-Type': 'application/json',
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
      },
      body: postData,
    ).timeout(const Duration(seconds: 8));

    if (res.statusCode != 200) return [];

    final json = jsonDecode(res.body) as Map<String, dynamic>;
    final sectionList = json['contents']?['tabbedSearchResultsRenderer']?['tabs']
            ?[0]?['tabRenderer']?['content']?['sectionListRenderer']?['contents']
        as List?;

    if (sectionList == null) return [];

    final tracks = <YoutubeTrack>[];

    for (final s in sectionList) {
      if (s is Map<String, dynamic> && s.containsKey('musicCardShelfRenderer')) {
        final card = s['musicCardShelfRenderer'] as Map<String, dynamic>;
        final title = (card['title']?['runs'] as List?)?.firstOrNull?['text']?.toString() ?? '';
        final subtitle = (card['subtitle']?['runs'] as List?)
            ?.map((r) => r['text']?.toString() ?? '')
            .join('') ?? '';
        final videoId = card['onTap']?['watchEndpoint']?['videoId']?.toString() ??
            card['title']?['runs']?[0]?['navigationEndpoint']?['watchEndpoint']?['videoId']?.toString();
        final thumbs = card['thumbnail']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails'] as List?;
        final thumb = upgradeCoverUrl(
          thumbs?.isNotEmpty == true ? thumbs!.last['url']?.toString() ?? '' : '',
        );

        if (title.isNotEmpty && videoId != null && videoId.isNotEmpty) {
          final parsed = parseInnerTubeSubtitle(subtitle);
          tracks.add(
            YoutubeTrack(
              id: videoId,
              title: title,
              artist: parsed.artist,
              durationSeconds: parsed.durationSeconds,
              thumbnailUrl: thumb,
            ),
          );
        }
      }

      if (s is Map<String, dynamic> && s.containsKey('itemSectionRenderer')) {
        final contents = s['itemSectionRenderer']?['contents'] as List?;
        if (contents != null) {
          for (final c in contents) {
            if (c is Map<String, dynamic> && c.containsKey('musicResponsiveListItemRenderer')) {
              final item = c['musicResponsiveListItemRenderer'] as Map<String, dynamic>;
              final flexCols = item['flexColumns'] as List?;
              if (flexCols == null || flexCols.isEmpty) continue;

              final col0 = flexCols.isNotEmpty && flexCols[0] is Map ? flexCols[0] as Map : null;
              final col0Renderer = col0?['musicResponsiveListItemFlexColumnRenderer'] as Map?;
              final titleRuns = col0Renderer?['text']?['runs'] as List?;
              final title = titleRuns != null
                  ? titleRuns.map((r) => (r is Map ? r['text']?.toString() : null) ?? '').join('')
                  : '';

              final col1 = flexCols.length > 1 && flexCols[1] is Map ? flexCols[1] as Map : null;
              final col1Renderer = col1?['musicResponsiveListItemFlexColumnRenderer'] as Map?;
              final subRuns = col1Renderer?['text']?['runs'] as List?;
              final subtitle = subRuns != null
                  ? subRuns.map((r) => (r is Map ? r['text']?.toString() : null) ?? '').join('')
                  : '';

              final thumbs = item['thumbnail']?['musicThumbnailRenderer']?['thumbnail']?['thumbnails'] as List?;
              final thumb = upgradeCoverUrl(
                thumbs?.isNotEmpty == true ? thumbs!.last['url']?.toString() ?? '' : '',
              );

              final videoId = item['overlay']?['musicItemThumbnailOverlayRenderer']?['content']
                          ?['musicPlayButtonRenderer']?['playNavigationEndpoint']?['watchEndpoint']
                          ?['videoId']
                      ?.toString() ??
                  item['playlistItemData']?['videoId']?.toString() ??
                  item['navigationEndpoint']?['watchEndpoint']?['videoId']?.toString();

              if (title.isNotEmpty && videoId != null && videoId.isNotEmpty) {
                final parsed = parseInnerTubeSubtitle(subtitle);
                tracks.add(
                  YoutubeTrack(
                    id: videoId,
                    title: title,
                    artist: parsed.artist,
                    durationSeconds: parsed.durationSeconds,
                    thumbnailUrl: thumb,
                  ),
                );
              }
            }
          }
        }
      }
    }

    return tracks;
  }

  /// Silently pre-resolves stream URLs for top visible tracks so tapping Play is instant (0ms lookup).
  void prefetchStreamUrls(Iterable<String> trackIds) {
    final ids = trackIds
        .where((id) =>
            id.isNotEmpty &&
            !id.startsWith('saavn_') &&
            !_streamCache.containsKey(id) &&
            !_inFlightStreams.containsKey(id))
        .take(3)
        .toList();
    for (final id in ids) {
      unawaited(getAudioStreamUrl(id).catchError((_) => null));
    }
  }

  final Map<String, Future<String?>> _inFlightStreams = {};

  /// Extracts direct audio stream URL (valid across entire session)
  Future<String?> getAudioStreamUrl(
    String trackId, {
    bool forceRefresh = false,
    bool preferLightAudio = false,
  }) async {
    if (forceRefresh) {
      _streamCache.remove(trackId);
      _streamCacheTime.remove(trackId);
    } else if (_streamCache.containsKey(trackId)) {
      final cachedUrl = _streamCache[trackId];
      final cacheTime = _streamCacheTime[trackId];
      if (cachedUrl != null &&
          cacheTime != null &&
          DateTime.now().difference(cacheTime).inHours < 8 &&
          isStreamFresh(cachedUrl)) {
        return cachedUrl;
      }
    }

    final existing = _inFlightStreams[trackId];
    if (existing != null && !forceRefresh) return existing;

    final future = _resolveAudioStreamUrl(
      trackId,
      preferLightAudio: preferLightAudio,
    );
    _inFlightStreams[trackId] = future;
    try {
      return await future;
    } finally {
      if (_inFlightStreams[trackId] == future) {
        _inFlightStreams.remove(trackId);
      }
    }
  }

  Future<String?> _resolveAudioStreamUrl(
    String trackId, {
    bool preferLightAudio = false,
  }) async {

    // 2. If it's a Saavn track ID, fetch song details directly
    if (trackId.startsWith('saavn_')) {
      try {
        final pid = trackId.replaceFirst('saavn_', '');
        final url = Uri.parse(
          'https://www.jiosaavn.com/api.php?__call=song.getDetails&pids=$pid&_format=json&_marker=0&cc=in',
        );
        final res = await http.get(url, headers: {
          'User-Agent':
              'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        }).timeout(const Duration(seconds: 8));

        if (res.statusCode == 200) {
          final json = jsonDecode(res.body) as Map<String, dynamic>;
          final songData = json[pid] as Map<String, dynamic>?;
          final encUrl = songData?['encrypted_media_url']?.toString() ?? '';
          if (encUrl.isNotEmpty) {
            final decrypted = _DesEcb.decrypt(encUrl, '38346591');
            if (decrypted.isNotEmpty) {
              final directUrl = decrypted
                  .replaceAll('_96.mp4', '_320.mp4')
                  .replaceAll('_160.mp4', '_320.mp4');
              _cacheResolvedStream(trackId, directUrl);
              return directUrl;
            }
          }
        }
      } catch (e) {
        debugPrint('[YoutubeMusicService] Error resolving Saavn details for $trackId: $e');
      }
    }

    // 2. Race fast direct InnerTube (/player), live Invidious APIs, and Piped in parallel.
    // Return direct HTTPS URL so Android MediaPlayer/ExoPlayer handles TLS, Range seeking,
    // and native buffering directly without Dart isolate proxy stalls.
    final fastRace = await _raceFastAudioExtractors(
      trackId,
      preferLightAudio: preferLightAudio,
    );
    if (fastRace != null && fastRace.isNotEmpty) {
      _cacheResolvedStream(trackId, fastRace);
      return fastRace;
    }

    // 3. Final fallback: YouTube Explode stream manifest (tight 4s cap)
    try {
      final manifest = await _client.videos.streamsClient.getManifest(
        trackId,
        ytClients: [
          YoutubeApiClient.ios,
          YoutubeApiClient.androidVr,
          YoutubeApiClient.safari,
        ],
      ).timeout(const Duration(seconds: 4));

      final mp4Streams = manifest.audioOnly.where(
        (s) =>
            s.container.name.toLowerCase() == 'mp4' ||
            s.codec.mimeType.contains('mp4') ||
            s.codec.mimeType.contains('aac'),
      );
      final audioStream = mp4Streams.isNotEmpty
          ? mp4Streams.withHighestBitrate()
          : manifest.audioOnly.withHighestBitrate();

      final rawStreamUrl = audioStream.url.toString();
      final streamUrl = await _wrapWithLocalAudioProxy(
        trackId,
        rawStreamUrl,
        'com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X)',
      );

      _cacheResolvedStream(trackId, streamUrl);

      return streamUrl;
    } catch (e) {
      debugPrint('[YoutubeMusicService] Failed to extract YouTube stream for $trackId: $e');
      try {
        _yt?.close();
      } catch (_) {}
      _yt = null;
      return null;
    }
  }

  /// Fast direct InnerTube /youtubei/v1/player resolution (ANDROID_VR + IOS in parallel).
  /// Resolves audio-only MP4/M4A streams, HLS live streams, or muxed MP4 fallbacks in ~500ms.
  Future<String?> _resolveViaDirectInnerTubePlayer(
    String videoId, {
    bool preferLightAudio = false,
  }) async {
    const iosUa = 'com.google.ios.youtube/19.45.4 (iPhone16,2; U; CPU iOS 18_1_0 like Mac OS X)';
    const vrUa =
        'com.google.android.apps.youtube.vr.oculus/1.56.21 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1)';

    Future<String?> queryClient({
      required Map<String, dynamic> clientPayload,
      required String ua,
    }) async {
      try {
        final res = await http
            .post(
              Uri.parse('https://www.youtube.com/youtubei/v1/player'),
              headers: {'Content-Type': 'application/json', 'User-Agent': ua},
              body: jsonEncode({
                'videoId': videoId,
                'context': {'client': clientPayload},
              }),
            )
            .timeout(const Duration(seconds: 5));
        if (res.statusCode != 200) return null;
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        if (json['playabilityStatus']?['status'] != 'OK') return null;

        final streamingData = json['streamingData'] as Map<String, dynamic>?;
        if (streamingData == null) return null;

        final candidates = <String>[];

        // 1. Prefer audio-only adaptive formats (audio/mp4 AAC/M4A first)
        final adaptive = (streamingData['adaptiveFormats'] as List?)
                ?.whereType<Map>()
                .where((f) => (f['mimeType']?.toString() ?? '').startsWith('audio/'))
                .toList() ??
            [];
        adaptive.sort((a, b) {
          final aMp4 = (a['mimeType']?.toString() ?? '').contains('audio/mp4') ? 1 : 0;
          final bMp4 = (b['mimeType']?.toString() ?? '').contains('audio/mp4') ? 1 : 0;
          if (bMp4 != aMp4) return bMp4.compareTo(aMp4);
          final aBit = (a['bitrate'] as num?)?.toInt() ?? 0;
          final bBit = (b['bitrate'] as num?)?.toInt() ?? 0;
          // For long-form podcasts (>= 15 min), prefer lighter 48-64kbps AAC (itag 139) for faster start.
          return preferLightAudio ? aBit.compareTo(bBit) : bBit.compareTo(aBit);
        });
        for (final f in adaptive.take(3)) {
          final u = f['url']?.toString();
          if (u != null && u.isNotEmpty) candidates.add(u);
        }

        // 2. HLS manifest (essential for live radio/24-7 streams like Lofi Girl)
        final hlsUrl = streamingData['hlsManifestUrl']?.toString();
        if (hlsUrl != null && hlsUrl.isNotEmpty) {
          candidates.add(hlsUrl);
        }

        // 3. Muxed MP4 fallback
        final formats = (streamingData['formats'] as List?)?.whereType<Map>().toList() ?? [];
        for (final f in formats.take(2)) {
          final u = f['url']?.toString();
          if (u != null && u.isNotEmpty) candidates.add(u);
        }

        // YouTube /player already returned playabilityStatus == 'OK' with direct
        // ANDROID_VR/IOS URLs; skip redundant pre-probe round-trip to cut 500-1000ms.
        if (candidates.isNotEmpty) {
          return candidates.first;
        }
      } catch (e) {
        debugPrint('[YoutubeMusicService] InnerTube player error ($videoId): $e');
      }
      return null;
    }

    return _firstNonNull([
      queryClient(
        ua: vrUa,
        clientPayload: const {
          'clientName': 'ANDROID_VR',
          'clientVersion': '1.56.21',
          'androidSdkVersion': 32,
          'hl': 'en',
          'gl': 'US',
        },
      ),
      queryClient(
        ua: iosUa,
        clientPayload: const {
          'clientName': 'IOS',
          'clientVersion': '19.45.4',
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'osName': 'iPhone',
          'osVersion': '18.1.0',
          'hl': 'en',
          'gl': 'US',
        },
      ),
    ], timeout: const Duration(seconds: 5));
  }

  Future<String?> _firstNonNull(
    Iterable<Future<String?>> futures, {
    Duration timeout = const Duration(seconds: 7),
  }) async {
    final list = futures.toList();
    if (list.isEmpty) return null;
    final completer = Completer<String?>();
    var remaining = list.length;
    for (final f in list) {
      f.then((url) {
        if (!completer.isCompleted && url != null && url.isNotEmpty) {
          completer.complete(url);
        }
      }).catchError((_) {}).whenComplete(() {
        remaining--;
        if (remaining == 0 && !completer.isCompleted) {
          completer.complete(null);
        }
      });
    }
    return completer.future.timeout(timeout, onTimeout: () => null);
  }

  Future<String?> _raceFastAudioExtractors(
    String videoId, {
    bool preferLightAudio = false,
  }) {
    return _firstNonNull([
      _resolveViaDirectInnerTubePlayer(
        videoId,
        preferLightAudio: preferLightAudio,
      ),
      _tryRenderExtractorAudio(videoId),
      _tryInvidiousAudioStreams(videoId),
      _tryPipedAudioStreams(videoId),
    ], timeout: const Duration(seconds: 4));
  }

  DateTime? _lastRenderWarmUpAt;

  /// Fire-and-forget ping so Render's free-tier container stays warm before user taps Play.
  void warmUpRenderExtractor() {
    final now = DateTime.now();
    if (_lastRenderWarmUpAt != null &&
        now.difference(_lastRenderWarmUpAt!).inMinutes < 10) {
      return;
    }
    _lastRenderWarmUpAt = now;
    unawaited(
      http
          .get(Uri.parse('${AppConstants.renderExtractorUrl}/health'))
          .timeout(const Duration(seconds: 25))
          .catchError((_) => http.Response('', 500)),
    );
  }

  Future<String?> _tryRenderExtractorAudio(String videoId) async {
    try {
      final res = await http
          .get(
            Uri.parse('${AppConstants.renderExtractorUrl}/audio?id=${Uri.encodeQueryComponent(videoId)}'),
            headers: const {'X-Extractor-Token': AppConstants.renderExtractorToken},
          )
          .timeout(const Duration(seconds: 4));
      if (res.statusCode != 200) return null;
      final data = jsonDecode(res.body);
      if (data is! Map) return null;
      final url = data['url']?.toString();
      if (url == null || !url.startsWith('http')) return null;
      final ua = (data['headers'] is Map && data['headers']['User-Agent'] != null)
          ? data['headers']['User-Agent'].toString()
          : 'Mozilla/5.0';
      if (await _probeUrlPlayable(url, ua)) {
        return url;
      }
    } catch (_) {}
    return null;
  }

  Future<List<String>> _getInvidiousHosts() async {
    if (_cachedInvidiousHosts != null &&
        _cachedInvidiousAt != null &&
        DateTime.now().difference(_cachedInvidiousAt!).inMinutes < 30) {
      return _cachedInvidiousHosts!;
    }
    // Return curated hosts immediately (0ms) and refresh public directory in background.
    final immediate = <String>[
      if (_lastWorkingInvidiousHost != null) _lastWorkingInvidiousHost!,
      ..._fallbackInvidiousHosts.where((h) => h != _lastWorkingInvidiousHost),
    ];
    _cachedInvidiousHosts = immediate;
    _cachedInvidiousAt = DateTime.now();

    unawaited(() async {
      try {
        final res = await http.get(
          Uri.parse('https://api.invidious.io/instances.json?sort_by=type,users'),
          headers: const {'User-Agent': 'Mozilla/5.0'},
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body);
          if (decoded is List) {
            final hosts = <String>[...immediate];
            for (final item in decoded) {
              if (item is List && item.length >= 2 && item[1] is Map) {
                final meta = item[1] as Map;
                if (meta['api'] == true &&
                    meta['type'] == 'https' &&
                    meta['uri'] is String) {
                  final u = meta['uri'] as String;
                  if (!hosts.contains(u)) hosts.add(u);
                }
              }
            }
            _cachedInvidiousHosts = hosts.take(5).toList();
          }
        }
      } catch (_) {}
    }());

    return immediate;
  }

  Future<String?> _tryInvidiousAudioStreams(String videoId) async {
    const ua = 'Mozilla/5.0';
    final hosts = await _getInvidiousHosts();
    final checks = hosts.take(5).map((host) async {
      try {
        final res = await http.get(
          Uri.parse('$host/api/v1/videos/$videoId'),
          headers: const {'User-Agent': ua},
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode != 200) return null;
        final data = jsonDecode(res.body);
        if (data is! Map<String, dynamic>) return null;
        final adaptive = data['adaptiveFormats'];
        if (adaptive is! List) return null;

        final audioFormats = adaptive
            .whereType<Map>()
            .where((f) =>
                (f['type']?.toString() ?? '').startsWith('audio/') &&
                (f['url']?.toString() ?? '').startsWith('http'))
            .toList();
        if (audioFormats.isEmpty) return null;

        audioFormats.sort((a, b) {
          final aMp4 = (a['type']?.toString() ?? '').contains('mp4') ? 1 : 0;
          final bMp4 = (b['type']?.toString() ?? '').contains('mp4') ? 1 : 0;
          if (bMp4 != aMp4) return bMp4.compareTo(aMp4);
          final aBit = int.tryParse(a['bitrate']?.toString() ?? '0') ?? 0;
          final bBit = int.tryParse(b['bitrate']?.toString() ?? '0') ?? 0;
          return bBit.compareTo(aBit);
        });

        for (final fmt in audioFormats.take(2)) {
          final candidateUrl = fmt['url']?.toString();
          if (candidateUrl != null &&
              candidateUrl.isNotEmpty &&
              await _probeUrlPlayable(candidateUrl, ua)) {
            _lastWorkingInvidiousHost = host;
            return candidateUrl;
          }
        }
        // Fallback: server-proxied stream bypasses IP-locked googlevideo URLs & geo-blocks
        final proxiedUrl = '$host/latest_version?id=$videoId&itag=140&local=true';
        if (await _probeUrlPlayable(proxiedUrl, ua)) {
          _lastWorkingInvidiousHost = host;
          return proxiedUrl;
        }
      } catch (_) {}
      return null;
    });
    return _firstNonNull(checks, timeout: const Duration(seconds: 4));
  }

  Future<String?> _tryPipedAudioStreams(String videoId) async {
    const ua =
        'Mozilla/5.0 (Linux; Android 14) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Mobile Safari/537.36';
    final checks = _pipedAudioHosts.map((host) async {
      try {
        final res = await http.get(
          Uri.parse('$host/streams/$videoId'),
          headers: const {'User-Agent': ua},
        ).timeout(const Duration(seconds: 4));
        if (res.statusCode != 200) return null;
        final data = jsonDecode(res.body);
        if (data is! Map<String, dynamic>) return null;
        final audioStreams = data['audioStreams'];
        if (audioStreams is! List || audioStreams.isEmpty) return null;

        final valid = audioStreams
            .whereType<Map>()
            .where((f) => (f['url']?.toString() ?? '').startsWith('http'))
            .toList();
        if (valid.isEmpty) return null;

        valid.sort((a, b) {
          final aMp4 = (a['mimeType']?.toString() ?? '').contains('mp4') ? 1 : 0;
          final bMp4 = (b['mimeType']?.toString() ?? '').contains('mp4') ? 1 : 0;
          if (bMp4 != aMp4) return bMp4.compareTo(aMp4);
          final aBit = (a['bitrate'] as num?)?.toInt() ?? 0;
          final bBit = (b['bitrate'] as num?)?.toInt() ?? 0;
          return bBit.compareTo(aBit);
        });

        final bestUrl = valid.first['url']?.toString();
        if (bestUrl == null || bestUrl.isEmpty) return null;
        if (await _probeUrlPlayable(bestUrl, ua)) {
          return bestUrl;
        }
      } catch (_) {}
      return null;
    });
    return _firstNonNull(checks, timeout: const Duration(seconds: 4));
  }

  Future<bool> _probeUrlPlayable(String url, String ua) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 3);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.followRedirects = true;
      req.headers.set('User-Agent', ua);
      req.headers.set(HttpHeaders.rangeHeader, 'bytes=0-1023');
      final res = await req.close().timeout(const Duration(seconds: 3));
      final ok = res.statusCode == 200 || res.statusCode == 206;
      await res.drain<void>();
      return ok;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }

  /// Retrieves an audio stream for downloading
  Future<Stream<List<int>>?> getDownloadAudioStream(String trackId) async {
    final streamUrl = await getAudioStreamUrl(trackId);
    if (streamUrl != null && streamUrl.isNotEmpty) {
      HttpClient? client;
      try {
        client = HttpClient();
        client.connectionTimeout = const Duration(seconds: 15);
        final request = await client.getUrl(Uri.parse(streamUrl));
        request.headers.set(
          'User-Agent',
          'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36',
        );
        request.headers.set('Accept', '*/*');
        final response = await request.close();
        if (response.statusCode >= 200 && response.statusCode < 300) {
          return response.transform(
            StreamTransformer<List<int>, List<int>>.fromHandlers(
              handleData: (data, sink) => sink.add(data),
              handleDone: (sink) {
                client?.close();
                sink.close();
              },
              handleError: (e, st, sink) {
                client?.close(force: true);
                sink.addError(e, st);
              },
            ),
          );
        }
        client.close(force: true);
      } catch (e) {
        client?.close(force: true);
        debugPrint('[YoutubeMusicService] HttpClient download stream error: $e');
      }
    }

    // Fallback: YouTube Explode stream client
    try {
      final manifest = await _client.videos.streamsClient.getManifest(
        trackId,
        ytClients: [
          YoutubeApiClient.ios,
          YoutubeApiClient.androidVr,
          YoutubeApiClient.safari,
        ],
      );
      final mp4Streams = manifest.audioOnly.where(
        (s) =>
            s.container.name.toLowerCase() == 'mp4' ||
            s.codec.mimeType.contains('mp4') ||
            s.codec.mimeType.contains('aac'),
      );
      final audioStream = mp4Streams.isNotEmpty
          ? mp4Streams.withHighestBitrate()
          : manifest.audioOnly.withHighestBitrate();

      return _client.videos.streamsClient.get(audioStream);
    } catch (e) {
      debugPrint('[YoutubeMusicService] Final fallback stream error for $trackId: $e');
      return null;
    }
  }

  void dispose() {
    _yt?.close();
    _yt = null;
  }
}
