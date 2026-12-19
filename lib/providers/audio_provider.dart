import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:just_audio/just_audio.dart' as ja;
import 'package:supabase_flutter/supabase_flutter.dart';
import '../features/music/models/music_models.dart';
import '../core/services/youtube_music_service.dart';
import '../core/services/music_download_service.dart';
import '../core/services/audio_handler.dart';
import '../core/services/local_cache_service.dart';
import '../core/services/device_status_service.dart';
import '../core/services/audio_cache_service.dart';
import '../data/services/firebase_service.dart';
import '../data/services/supabase_service.dart';
import 'auth_provider.dart';

class AudioProvider extends ChangeNotifier {
  final SanctuaryAudioHandler? audioHandler;

  // -------------------------------------------------------------
  // 1. SONGS & PLAYLIST STATE
  // -------------------------------------------------------------
  final AudioPlayer _songPlayer = AudioPlayer();
  // Single persistent AndroidX Media3 ExoPlayer instance (zero per-track player teardown/recreate).
  final ja.AudioPlayer _jaPlayer = ja.AudioPlayer();
  bool _jaInitialized = false;
  bool _useExoForCurrent = false;
  bool _exoCompletionFired = false;
  bool _exoUserPaused = false;
  AudioPlayer? _crossfadePlayer;

  void _ensureJaListeners() {
    if (_jaInitialized) return;
    _jaInitialized = true;
    _jaPlayer.playerStateStream.listen((state) {
      if (!_useExoForCurrent) return;
      final isBuf = state.processingState == ja.ProcessingState.loading ||
          state.processingState == ja.ProcessingState.buffering;
      bool shouldNotify = false;
      if (isBuf && !_exoUserPaused) {
        if (!_isSongBuffering) {
          _isSongBuffering = true;
          shouldNotify = true;
        }
      } else if ((!isBuf || _exoUserPaused) && _isSongBuffering) {
        _isSongBuffering = false;
        _bufferingSongTitle = null;
        shouldNotify = true;
      }
      if (!_exoUserPaused && state.playing != _isSongPlaying) {
        _isSongPlaying = state.playing;
        _applyAtmosphereVolumes();
        _syncNotificationState();
        shouldNotify = true;
      }
      if (shouldNotify) notifyListeners();

      if (state.processingState == ja.ProcessingState.completed &&
          !_exoCompletionFired) {
        _exoCompletionFired = true;
        _recordArtistTaste(currentSong.artist, 2);
        if (_sleepAtEndOfTrack) {
          _sleepAtEndOfTrack = false;
          _isSongPlaying = false;
          _songPosition = Duration.zero;
          songPositionNotifier.value = Duration.zero;
          _syncNotificationState();
          notifyListeners();
          return;
        }
        if (_isRepeatOne) {
          seekSong(Duration.zero);
          _jaPlayer.play();
          _exoCompletionFired = false;
        } else {
          nextSong(isAutoAdvance: true);
        }
      }
    });

    _jaPlayer.positionStream.listen((pos) {
      if (!_useExoForCurrent) return;
      _songPosition = pos;
      songPositionNotifier.value = pos;
      if (_isSongPlaying && currentSong.id != 'empty') {
        _savePodcastProgressIfNeeded(currentSong, pos, _songDuration);
      }
      if (audioHandler != null && _isSongPlaying) {
        audioHandler!.updatePlaybackState(
          isPlaying: _isSongPlaying,
          position: pos,
          duration: _songDuration,
        );
      }
      if (_isSongPlaying &&
          _songs.length > 1 &&
          !_isRepeatOne &&
          _songDuration.inSeconds > 20) {
        final rem = _songDuration.inSeconds - pos.inSeconds;
        if (rem > 0 && rem <= 18) {
          final nextIdx = (_currentSongIndex + 1) % _songs.length;
          final nextTrack = _songs[nextIdx];
          final nextYt = nextTrack.youtubeId;
          if (nextYt != null &&
              nextYt.isNotEmpty &&
              _prefetchedNextTrackId != nextYt) {
            _prefetchedNextTrackId = nextYt;
            unawaited(
              YoutubeMusicService.instance.getAudioStreamUrl(nextYt).then((url) {
                if (url != null && url.isNotEmpty) {
                  unawaited(AudioCacheService.cacheSongById(nextTrack.id, url));
                }
              }).catchError((_) {}),
            );
          }
        }
      }
    });

    _jaPlayer.durationStream.listen((dur) {
      if (!_useExoForCurrent || dur == null || dur.inSeconds <= 0) return;
      if (dur != _songDuration) {
        _songDuration = dur;
        _syncNotificationState();
        notifyListeners();
      }
    });
  }

  void _disposeExoPlayer() {
    _useExoForCurrent = false;
    _exoCompletionFired = false;
    unawaited(_jaPlayer.pause().catchError((_) {}));
  }

  int _lastSavedPodcastSec = 0;

  void _savePodcastProgressIfNeeded(SongItem song, Duration pos, Duration dur) {
    if (song.durationSeconds < 600 && dur.inSeconds < 600) return;
    final key = 'podcast_pos_${song.id}';
    if (dur.inSeconds > 0 && pos.inSeconds >= dur.inSeconds - 10) {
      LocalCacheService.prefs.remove(key);
      _lastSavedPodcastSec = 0;
      return;
    }
    if ((pos.inSeconds - _lastSavedPodcastSec).abs() >= 10 && pos.inSeconds > 10) {
      _lastSavedPodcastSec = pos.inSeconds;
      LocalCacheService.prefs.setInt(key, pos.inSeconds);
    }
  }

  int _getSavedPodcastPositionSec(SongItem song) {
    if (song.durationSeconds < 600) return 0;
    final saved = LocalCacheService.prefs.getInt('podcast_pos_${song.id}') ?? 0;
    if (saved > 10 && (song.durationSeconds <= 0 || saved < song.durationSeconds - 15)) {
      return saved;
    }
    return 0;
  }

  void _recordArtistTaste(String artist, int delta) {
    final clean = artist.split(',').first.trim();
    if (clean.isEmpty ||
        clean.toLowerCase().contains('youtube') ||
        clean.toLowerCase().contains('sanctuary')) {
      return;
    }
    try {
      final raw = LocalCacheService.prefs.getString('taste_artist_scores_v1');
      final Map<String, dynamic> scores =
          (raw != null && raw.isNotEmpty) ? Map<String, dynamic>.from(jsonDecode(raw) as Map) : {};
      final cur = (scores[clean] as num?)?.toInt() ?? 0;
      scores[clean] = (cur + delta).clamp(-5, 20);
      unawaited(LocalCacheService.prefs.setString('taste_artist_scores_v1', jsonEncode(scores)));
    } catch (_) {}
  }

  String? _topTasteArtist() {
    try {
      final raw = LocalCacheService.prefs.getString('taste_artist_scores_v1');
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

  /// Streams remote HTTPS/YouTube/Saavn/HLS audio via a SINGLE persistent just_audio
  /// ExoPlayer instance (no per-track player teardown/recreation, instant reuse).
  Future<bool> _playWithExo(String url, int sessionId) async {
    final sw = Stopwatch()..start();
    _ensureJaListeners();
    _exoUserPaused = false;
    _exoCompletionFired = false;
    _useExoForCurrent = true;
    _isSongBuffering = true;
    notifyListeners();
    unawaited(_songPlayer.stop().catchError((_) {}));
    try {
      await _jaPlayer
          .setUrl(
            url,
            headers: const {
              'User-Agent': 'Dalvik/2.1.0 (Linux; U; Android 14)',
            },
          )
          .timeout(const Duration(seconds: 6));
      if (sessionId != _playSessionId || !_isSongPlaying) {
        await _jaPlayer.pause();
        return false;
      }
      await _jaPlayer.setVolume(1.0);
      if (_playbackSpeed != 1.0) {
        await _jaPlayer.setSpeed(_playbackSpeed);
      }
      final dur = _jaPlayer.duration;
      if (dur != null && dur.inSeconds > 0) {
        _songDuration = dur;
      }
      final resumeSec = _getSavedPodcastPositionSec(currentSong);
      if (resumeSec > 0 && _songPosition.inSeconds <= 2) {
        final target = Duration(seconds: resumeSec);
        await _jaPlayer.seek(target);
        _songPosition = target;
        songPositionNotifier.value = target;
        _lastSavedPodcastSec = resumeSec;
      }
      if (!_isSongPlaying || sessionId != _playSessionId) {
        return false;
      }
      unawaited(_jaPlayer.play());
      final initMs = sw.elapsedMilliseconds;
      final src = url.contains('saavncdn')
          ? 'saavn'
          : url.contains('googlevideo')
              ? 'youtube'
              : url.contains('latest_version')
                  ? 'invidious'
                  : 'remote';
      _lastPlaybackMetrics = (
        trackId: currentSong.id,
        source: src,
        resolveMs: 0,
        initMs: initMs,
        totalMs: initMs,
      );
      debugPrint('[AudioPerf] engine=just_audio source=$src init_ms=$initMs track=${currentSong.title}');
      return true;
    } catch (e) {
      debugPrint('[AudioProvider] just_audio error: $e');
      rethrow;
    }
  }

  Source _resolveSource(String path, {bool isLocal = false}) {
    if (isLocal) {
      return DeviceFileSource(path);
    } else if (path.startsWith('audio/') || path.startsWith('assets/')) {
      final assetPath = path.startsWith('assets/') ? path.substring(7) : path;
      return AssetSource(assetPath);
    } else if (path.startsWith('http://') || path.startsWith('https://')) {
      return UrlSource(path);
    } else {
      return DeviceFileSource(path);
    }
  }

  static final List<SongItem> _defaultTemplateSongs = [];

  List<SongItem> _songs = [];
  final Set<String> _deletedSongIds = {};
  final Set<String> _favoriteSongIds = {};
  StreamSubscription? _musicCloudSub;
  StreamSubscription? _playlistFirebaseSub;

  final List<PlaylistItem> _playlists = [
    PlaylistItem(
      id: 'pl_1',
      title: 'Calm evenings',
      coverColor: const Color(0xFF2DD4BF),
      songIds: [],
    ),
    PlaylistItem(
      id: 'pl_2',
      title: 'Night Sanctuary',
      coverColor: const Color(0xFFF97316),
      songIds: [],
    ),
  ];

  int _currentSongIndex = 0;
  int _playSessionId = 0;
  bool _isSongPlaying = false;
  bool _isSongBuffering = false;
  String? _bufferingSongTitle;
  String? _lastPlayError;
  Duration _songPosition = Duration.zero;
  final ValueNotifier<Duration> songPositionNotifier = ValueNotifier<Duration>(Duration.zero);
  Duration _songDuration = const Duration(minutes: 3, seconds: 42);
  String? _prefetchedNextTrackId;

  // Sleep Timer state
  Timer? _sleepTimer;
  Duration? _sleepTimerRemaining;
  bool _sleepAtEndOfTrack = false;
  Duration? get sleepTimerRemaining => _sleepTimerRemaining;
  bool get sleepAtEndOfTrack => _sleepAtEndOfTrack;

  // Playback Speed (useful for 2h+ podcasts & lofi)
  double _playbackSpeed = 1.0;
  double get playbackSpeed => _playbackSpeed;

  Future<void> cyclePlaybackSpeed() async {
    const speeds = [1.0, 1.25, 1.5, 0.85];
    final idx = speeds.indexWhere((s) => (s - _playbackSpeed).abs() < 0.01);
    _playbackSpeed = speeds[(idx + 1) % speeds.length];
    notifyListeners();
    try {
      if (_useExoForCurrent) {
        await _jaPlayer.setSpeed(_playbackSpeed);
      } else {
        await _songPlayer.setPlaybackRate(_playbackSpeed);
      }
    } catch (_) {}
  }

  // Listen Together host/shared control & reactions
  String? _remoteControlHostUid;
  int _reactionSeq = 0;
  final ValueNotifier<({String emoji, int seq})?> roomReactionNotifier =
      ValueNotifier<({String emoji, int seq})?>(null);
  bool get canControlSharedPlayback =>
      !_isListenTogetherActive ||
      _remoteControlHostUid == null ||
      _remoteControlHostUid == _syncUserId;
  bool get isPartnerLeading =>
      _isListenTogetherActive &&
      _remoteControlHostUid != null &&
      _remoteControlHostUid != _syncUserId;
  bool _isShuffle = false;
  bool _isRepeatOne = false;
  bool _allowBackgroundPlayback = true;
  bool _autoPlaySimilarVibes = true;
  final List<SongItem> _recentlyPlayed = [];
  List<YoutubeTrack> _upNextRecommendations = [];
  String? _lastRecommendedSeedId;

  // Discovery feed shelves (cached for instant UI switching)
  bool _isDiscoveryLoading = false;
  DateTime? _lastDiscoveryFetchedAt;
  List<YoutubeTrack> _trendingTracks = [];
  List<YoutubeTrack> _popularHindiTracks = [];
  List<YoutubeTrack> _popularEnglishTracks = [];
  List<YoutubeTrack> _discoverMixTracks = [];
  List<YoutubeTrack> _podcastTracks = [];
  ({String trackId, String source, int resolveMs, int initMs, int totalMs})?
      _lastPlaybackMetrics;
  ({String trackId, String source, int resolveMs, int initMs, int totalMs})?
      get lastPlaybackMetrics => _lastPlaybackMetrics;

  // -------------------------------------------------------------
  // 2. LISTEN TOGETHER (PARTNER SYNC)
  // -------------------------------------------------------------
  bool _isListenTogetherActive = false;
  String _listenController = 'both'; // 'both' or 'me'
  String _syncSpaceId = '';
  String _syncUserId = '';
  String? _lastHandledSyncEventId;
  RealtimeChannel? _syncChannel;
  bool _ignoreIncomingSync = false;

  // -------------------------------------------------------------
  // 3. ATMOSPHERE SOUNDSCAPES MULTI-TRACK MIXER
  // -------------------------------------------------------------
  final Map<String, AudioPlayer> _stemPlayers = {
    'rain': AudioPlayer(),
    'birds': AudioPlayer(),
    'wind': AudioPlayer(),
    'ocean': AudioPlayer(),
    'fire': AudioPlayer(),
  };

  final Map<String, AtmosphereStem> _atmosphereStems = {
    'rain': AtmosphereStem(
      id: 'rain',
      title: 'Rain',
      icon: Icons.water_drop_outlined,
      audioUrl: 'audio/rain.mp3',
      iconColor: const Color(0xFF2DD4BF),
      volume: 0.70,
    ),
    'birds': AtmosphereStem(
      id: 'birds',
      title: 'Birds',
      icon: Icons.eco_outlined,
      audioUrl: 'audio/birds.mp3',
      iconColor: const Color(0xFF86EFAC),
      volume: 0.30,
    ),
    'wind': AtmosphereStem(
      id: 'wind',
      title: 'Wind',
      icon: Icons.air_rounded,
      audioUrl: 'audio/breeze.mp3',
      iconColor: const Color(0xFF38BDF8),
      volume: 0.20,
    ),
    'ocean': AtmosphereStem(
      id: 'ocean',
      title: 'Ocean waves',
      icon: Icons.waves_rounded,
      audioUrl: 'audio/ocean.mp3',
      iconColor: const Color(0xFF60A5FA),
      volume: 0.0,
    ),
    'fire': AtmosphereStem(
      id: 'fire',
      title: 'Fire crackle',
      icon: Icons.local_fire_department_outlined,
      audioUrl: 'audio/fireplace.mp3',
      iconColor: const Color(0xFFFB923C),
      volume: 0.0,
    ),
  };

  double _masterAtmosphereVolume = 0.65;
  bool _isAtmospherePlaying = false;
  String _activePreset = 'Calm';

  // -------------------------------------------------------------
  // 4. DUCKING FOR MEDIA (WHISPERS / LIGHTBOX)
  // -------------------------------------------------------------
  bool _wasSongPlayingBeforeDuck = false;
  bool _wasAtmospherePlayingBeforeDuck = false;

  // -------------------------------------------------------------
  // GETTERS
  // -------------------------------------------------------------
  List<SongItem> get songs => List.unmodifiable(_songs);
  Set<String> get favoriteSongIds => Set.unmodifiable(_favoriteSongIds);
  bool isFavorite(String songId) => _favoriteSongIds.contains(songId);
  List<SongItem> get favoriteSongs => _songs.where((s) => _favoriteSongIds.contains(s.id)).toList();
  int get favoriteCount => favoriteSongs.length;
  List<SongItem> get upcomingSongs {
    if (_songs.isEmpty || _currentSongIndex >= _songs.length - 1) return [];
    return List.unmodifiable(_songs.sublist(_currentSongIndex + 1));
  }
  List<PlaylistItem> get playlists => List.unmodifiable(_playlists);
  int get currentSongIndex => _currentSongIndex;
  SongItem get currentSong {
    if (_songs.isEmpty) {
      return SongItem(
        id: 'empty',
        title: 'No songs in sanctuary',
        artist: 'Tap + above to add tracks',
        durationSeconds: 0,
        audioUrl: '',
        coverColor: const Color(0xFF2DD4BF),
      );
    }
    final safeIndex = _currentSongIndex.clamp(0, _songs.length - 1);
    return _songs[safeIndex];
  }
  bool get isSongPlaying => _isSongPlaying && _songs.isNotEmpty;
  bool get isSongBuffering => _isSongBuffering;
  String? get bufferingSongTitle => _bufferingSongTitle;
  String? get lastPlayError => _lastPlayError;
  void clearPlayError() => _lastPlayError = null;
  bool get isPlaying => (_isSongPlaying && _songs.isNotEmpty) || _isAtmospherePlaying;
  String get currentTrackTitle => currentSong.title;
  Duration get songPosition => _songPosition;
  Duration get songDuration => _songDuration;
  bool get isShuffle => _isShuffle;
  bool get isRepeatOne => _isRepeatOne;
  bool get allowBackgroundPlayback => _allowBackgroundPlayback;
  bool get autoPlaySimilarVibes => _autoPlaySimilarVibes;
  List<SongItem> get recentlyPlayed => List.unmodifiable(_recentlyPlayed);
  List<YoutubeTrack> get upNextRecommendations => List.unmodifiable(_upNextRecommendations);
  bool get isDiscoveryLoading => _isDiscoveryLoading;
  List<YoutubeTrack> get trendingTracks => List.unmodifiable(_trendingTracks);
  List<YoutubeTrack> get popularHindiTracks => List.unmodifiable(_popularHindiTracks);
  List<YoutubeTrack> get popularEnglishTracks => List.unmodifiable(_popularEnglishTracks);
  List<YoutubeTrack> get discoverMixTracks => List.unmodifiable(_discoverMixTracks);
  List<YoutubeTrack> get podcastTracks => List.unmodifiable(_podcastTracks);

  void toggleAutoPlaySimilarVibes() {
    _autoPlaySimilarVibes = !_autoPlaySimilarVibes;
    notifyListeners();
  }

  bool get isListenTogetherActive => _isListenTogetherActive;
  String get listenController => _listenController;

  Map<String, AtmosphereStem> get atmosphereStems => _atmosphereStems;
  double get masterAtmosphereVolume => _masterAtmosphereVolume;
  bool get isAtmospherePlaying => _isAtmospherePlaying;
  String get activePreset => _activePreset;

  AudioProvider({this.audioHandler}) {
    AuthProvider.registerSignOutHook(resetState);
    _loadPersistedSongs();
    _initHandlerCallbacks();
    _initSongListeners();
    _initAtmospherePlayers();
  }

  /// Wipes ALL audio player and music state when user logs out.
  void resetState() {
    _musicCloudSub?.cancel();
    _playlistFirebaseSub?.cancel();
    _syncChannel?.unsubscribe();
    _musicCloudSub = null;
    _playlistFirebaseSub = null;
    _syncChannel = null;
    _syncSpaceId = '';

    try { _songPlayer.stop(); } catch (_) {}
    pauseAtmosphere();

    _songs = [];
    _deletedSongIds.clear();
    _favoriteSongIds.clear();
    _categoryCache.clear();
    _upNextRecommendations.clear();
    _playlists.clear();
    _playlists.addAll([
      PlaylistItem(id: 'pl_1', title: 'Calm evenings', coverColor: const Color(0xFF2DD4BF), songIds: []),
      PlaylistItem(id: 'pl_2', title: 'Night Sanctuary', coverColor: const Color(0xFFF97316), songIds: []),
      PlaylistItem(id: 'pl_3', title: 'Road Trips', coverColor: const Color(0xFF6366F1), songIds: []),
    ]);
    _currentSongIndex = 0;
    _isSongPlaying = false;
    _isAtmospherePlaying = false;
    _songPosition = Duration.zero;
    _songDuration = Duration.zero;
    notifyListeners();
  }

  /// Eliminates duplicate tracks by unique ID and normalized title+artist
  List<SongItem> _deduplicateSongs(List<SongItem> songs) {
    final seenIds = <String>{};
    final seenTitles = <String>{};
    final unique = <SongItem>[];
    for (final s in songs) {
      if (_deletedSongIds.contains(s.id)) continue;
      final titleKey = '${s.title.trim().toLowerCase()}_${s.artist.trim().toLowerCase()}';
      if (!seenIds.contains(s.id) && !seenTitles.contains(titleKey)) {
        seenIds.add(s.id);
        if (s.title.trim().isNotEmpty) seenTitles.add(titleKey);
        unique.add(s);
      }
    }
    return unique;
  }

  /// Sanitizes playlists to ensure unique songIds and consistent clean state
  List<PlaylistItem> _sanitizePlaylists(List<PlaylistItem> playlists) {
    return playlists.map<PlaylistItem>((pl) {
      final seen = <String>{};
      final uniqueIds = <String>[];
      for (final id in pl.songIds) {
        if (id.trim().isNotEmpty && seen.add(id.trim())) {
          uniqueIds.add(id.trim());
        }
      }
      return pl.copyWith(songIds: uniqueIds);
    }).toList();
  }

  void _loadPersistedSongs() {
    try {
      final deleted = LocalCacheService.getCachedDeletedSongIds();
      _deletedSongIds.addAll(deleted);

      final cached = LocalCacheService.getCachedSongs();
      if (cached != null) {
        _songs = _deduplicateSongs(cached
            .map((e) => SongItem.fromJson(e))
            .where((s) => !_deletedSongIds.contains(s.id))
            .toList());
      } else {
        _songs = [];
      }

      final cachedPlaylists = LocalCacheService.getCachedPlaylists();
      if (cachedPlaylists != null) {
        _playlists.clear();
        _playlists.addAll(_sanitizePlaylists(cachedPlaylists.map((e) => PlaylistItem.fromJson(e)).toList()));
      }

      final cachedFavs = LocalCacheService.prefs.getStringList('favorite_song_ids');
      if (cachedFavs != null) {
        _favoriteSongIds.clear();
        _favoriteSongIds.addAll(cachedFavs);
      }
    } catch (_) {
      _songs = [];
    }
  }

  /// Toggles favorite/starred status for a song and persists locally & cloud
  Future<void> toggleFavorite(String songId) async {
    if (songId.isEmpty || songId == 'empty') return;
    if (_favoriteSongIds.contains(songId)) {
      _favoriteSongIds.remove(songId);
    } else {
      _favoriteSongIds.add(songId);
    }
    notifyListeners();
    try {
      await LocalCacheService.prefs.setStringList('favorite_song_ids', _favoriteSongIds.toList());
      if (_syncSpaceId.isNotEmpty) {
        await SupabaseService.upsertAppContent('favorite_songs_$_syncSpaceId', {
          'favorites': _favoriteSongIds.toList(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      }
    } catch (_) {}
  }

  /// Plays all starred favorite songs from the sanctuary library
  void playFavoriteSongs({int initialIndex = 0}) {
    final favs = favoriteSongs;
    if (favs.isEmpty) return;
    final target = favs[initialIndex.clamp(0, favs.length - 1)];
    final songIndex = _songs.indexOf(target);
    if (songIndex != -1) {
      selectSong(songIndex);
    }
  }

  void _initHandlerCallbacks() {
    if (audioHandler != null) {
      audioHandler!.onPlayCallback = resumeSong;
      audioHandler!.onPauseCallback = pauseSong;
      audioHandler!.onSkipNextCallback = nextSong;
      audioHandler!.onSkipPreviousCallback = prevSong;
      audioHandler!.onSeekCallback = seekSong;
    }
  }

  void _syncNotificationState() {
    if (_isSongPlaying && _songs.isNotEmpty && currentSong.id != 'empty') {
      DeviceStatusService.setNowPlaying(
        title: currentSong.title,
        artist: currentSong.artist,
      );
    } else {
      DeviceStatusService.setNowPlaying(title: null, artist: null);
    }
    if (audioHandler == null) return;
    if (_allowBackgroundPlayback || _isSongPlaying) {
      audioHandler!.updateSong(
        id: currentSong.id,
        title: currentSong.title,
        artist: currentSong.artist,
        duration: _songDuration,
        artUri: currentSong.thumbnailUrl != null ? Uri.tryParse(currentSong.thumbnailUrl!) : null,
      );
      audioHandler!.updatePlaybackState(
        isPlaying: _isSongPlaying,
        position: _songPosition,
        duration: _songDuration,
      );
    } else {
      audioHandler!.clearNotification();
    }
  }

  void _initSongListeners() {
    // Configure audio focus so it auto-pauses when other apps or phone calls play audio
    _songPlayer.setAudioContext(
      AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: true,
          stayAwake: true,
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gain,
        ),
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {AVAudioSessionOptions.duckOthers},
        ),
      ),
    );

    // Strictly bind playing state to real player state!
    _songPlayer.onPlayerStateChanged.listen((state) {
      if (_useExoForCurrent) return;
      _isSongPlaying = state == PlayerState.playing;
      _applyAtmosphereVolumes(); // Smart ducking!
      _syncNotificationState(); // Status bar notification!
      notifyListeners();
    });

    _songPlayer.onPositionChanged.listen((pos) {
      if (_useExoForCurrent) return;
      _songPosition = pos;
      songPositionNotifier.value = pos;
      if (audioHandler != null && _isSongPlaying) {
        audioHandler!.updatePlaybackState(
          isPlaying: _isSongPlaying,
          position: pos,
          duration: _songDuration,
        );
      }
      // Zero-gap next-track stream prefetch when <= 18s remain
      if (_isSongPlaying &&
          _songs.length > 1 &&
          !_isRepeatOne &&
          _songDuration.inSeconds > 20) {
        final rem = _songDuration.inSeconds - pos.inSeconds;
        if (rem > 0 && rem <= 18) {
          final nextIdx = (_currentSongIndex + 1) % _songs.length;
          final nextTrack = _songs[nextIdx];
          final nextYt = nextTrack.youtubeId;
          if (nextYt != null &&
              nextYt.isNotEmpty &&
              _prefetchedNextTrackId != nextYt) {
            _prefetchedNextTrackId = nextYt;
            unawaited(
              YoutubeMusicService.instance.getAudioStreamUrl(nextYt).then((url) {
                if (url != null && url.isNotEmpty) {
                  unawaited(AudioCacheService.cacheSongById(nextTrack.id, url));
                }
              }).catchError((_) {}),
            );
          }
        }
      }
      // Zero UI jank: do NOT call notifyListeners() here to prevent entire app rebuild cascades!
    });

    _songPlayer.onDurationChanged.listen((dur) {
      if (_useExoForCurrent) return;
      if (dur.inSeconds > 0) {
        _songDuration = dur;
        _syncNotificationState();
        notifyListeners();
      }
    });

    // Auto-advance with continuous 1-by-1 playback
    _songPlayer.onPlayerComplete.listen((_) {
      if (_useExoForCurrent) return;
      if (_sleepAtEndOfTrack) {
        _sleepAtEndOfTrack = false;
        _isSongPlaying = false;
        _songPosition = Duration.zero;
        songPositionNotifier.value = Duration.zero;
        _syncNotificationState();
        notifyListeners();
        return;
      }
      if (_isRepeatOne) {
        seekSong(Duration.zero);
        _songPlayer.resume();
      } else {
        nextSong(isAutoAdvance: true);
      }
    });
  }

  void _initAtmospherePlayers() {
    for (final entry in _stemPlayers.entries) {
      entry.value.setReleaseMode(ReleaseMode.loop);
      entry.value.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: true,
            stayAwake: false, // In-app only!
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.media,
            audioFocus: AndroidAudioFocus.gainTransientMayDuck,
          ),
          iOS: AudioContextIOS(
            category: AVAudioSessionCategory.ambient,
          ),
        ),
      );
    }
  }

  // -------------------------------------------------------------
  // SONG CONTROLS & SMOOTH PLAYBACK (Instant Optimistic Feedback)
  // -------------------------------------------------------------
  Future<void> toggleSongPlay() async {
    final willPlay = !_isSongPlaying;
    _isSongPlaying = willPlay;
    _syncNotificationState();
    notifyListeners(); // 0ms instant UI reaction on play/pause tap!

    if (willPlay) {
      await resumeSong();
    } else {
      await pauseSong();
    }
  }

  Future<void> resumeSong() async {
    // Optimistic immediate UI update (0ms delay):
    _exoUserPaused = false;
    _isSongPlaying = true;
    notifyListeners();

    try {
      if (_useExoForCurrent) {
        if (_exoCompletionFired ||
            _jaPlayer.processingState == ja.ProcessingState.idle ||
            _jaPlayer.processingState == ja.ProcessingState.completed) {
          await _playCurrentSongWithCrossfade();
        } else {
          unawaited(_jaPlayer.play());
          _syncNotificationState();
        }
        _broadcastSync('PLAY', _songPosition.inSeconds);
        notifyListeners();
      } else if (_songPosition == Duration.zero ||
          _songPlayer.state == PlayerState.stopped ||
          _songPlayer.state == PlayerState.completed) {
        await _playCurrentSongWithCrossfade();
        _broadcastSync('PLAY', _songPosition.inSeconds);
      } else {
        await _songPlayer.resume();
        _syncNotificationState();
        _broadcastSync('PLAY', _songPosition.inSeconds);
        notifyListeners();
      }
    } catch (e) {
      debugPrint('resumeSong error: $e, recovering with fresh play');
      await _playCurrentSongWithCrossfade();
    }
  }

  Future<void> pauseSong() async {
    try {
      _exoUserPaused = true;
      _isSongPlaying = false;
      _isSongBuffering = false;
      _bufferingSongTitle = null;
      _syncNotificationState();
      _broadcastSync('PAUSE', _songPosition.inSeconds);
      notifyListeners();
      if (_useExoForCurrent) {
        await _jaPlayer.pause();
      } else {
        await _songPlayer.pause();
      }
    } catch (_) {}
  }

  /// Prefetches the next upcoming track's audio stream in the background
  /// Ensures 0ms instant transition when advancing to the next track!
  void _prefetchUpcomingTrack() {
    if (_songs.length <= 1) return;
    final count = _songs.length > 2 ? 2 : 1;
    for (int offset = 1; offset <= count; offset++) {
      final targetIdx = (_currentSongIndex + offset) % _songs.length;
      final targetTrack = _songs[targetIdx];
      if (targetTrack.isLocal) continue;

      final localPath =
          MusicDownloadService.instance.getLocalFilePath(targetTrack.id);
      if (localPath != null && File(localPath).existsSync()) continue;

      if (YoutubeMusicService.isStreamFresh(targetTrack.audioUrl)) {
        if (targetTrack.audioUrl.startsWith('http')) {
          unawaited(
            AudioCacheService.cacheSongById(targetTrack.id, targetTrack.audioUrl),
          );
        }
        continue;
      }

      final trackId = targetTrack.youtubeId ?? targetTrack.id;
      unawaited(
        YoutubeMusicService.instance.getAudioStreamUrl(trackId).then((freshUrl) {
          if (freshUrl != null && freshUrl.isNotEmpty) {
            if (targetIdx < _songs.length && _songs[targetIdx].id == targetTrack.id) {
              _songs[targetIdx] = targetTrack.copyWith(audioUrl: freshUrl);
            }
            if (freshUrl.startsWith('http')) {
              unawaited(AudioCacheService.cacheSongById(targetTrack.id, freshUrl));
            }
          }
        }).catchError((e) {
          debugPrint('[AudioProvider] Prefetch error for ${targetTrack.title}: $e');
        }),
      );
    }
  }

  /// Plays a track from YouTube Music or local offline cache
  Future<void> playYoutubeTrack(YoutubeTrack track) async {
    final localPath = MusicDownloadService.instance.getLocalFilePath(track.id);
    String audioUrl = '';
    bool isLocal = false;

    if (localPath != null && File(localPath).existsSync()) {
      audioUrl = localPath;
      isLocal = true;
    } else if (track.audioStreamUrl != null &&
        track.audioStreamUrl!.isNotEmpty &&
        YoutubeMusicService.isStreamFresh(track.audioStreamUrl!)) {
      audioUrl = track.audioStreamUrl!;
      isLocal = false;
    }

    final newSong = SongItem(
      id: track.id,
      youtubeId: track.id,
      title: track.title,
      artist: track.artist,
      durationSeconds: track.durationSeconds,
      audioUrl: audioUrl,
      coverColor: const Color(0xFFD97706),
      isLocal: isLocal,
      addedBy: 'Sanctuary Audio',
      thumbnailUrl: track.thumbnailUrl,
    );

    final existingIdx = _songs.indexWhere((s) => s.id == newSong.id || s.youtubeId == newSong.id);
    if (existingIdx != -1) {
      _songs[existingIdx] = newSong;
      _currentSongIndex = existingIdx;
    } else {
      _songs.insert(0, newSong);
      _currentSongIndex = 0;
    }

    _songPosition = Duration.zero;
    songPositionNotifier.value = Duration.zero;
    _songDuration = Duration(seconds: newSong.durationSeconds);
    _isSongPlaying = true;
    _isSongBuffering = !isLocal;
    _exoUserPaused = false;
    _lastPlayError = null;
    _syncNotificationState();
    notifyListeners(); // 0ms instant UI reaction

    final scheduledSession = _playSessionId + 1;
    Future.microtask(() {
      _persistSongs();
      _recordRecentlyPlayed(newSong);
    });
    Future.delayed(const Duration(seconds: 2), () {
      if (_playSessionId == scheduledSession) {
        unawaited(_prefetchSimilarRecommendations(newSong));
      }
    });
    _broadcastSync('SELECT', 0);
    await _playCurrentSongWithCrossfade();
  }

  Future<void> selectSong(int index) async {
    if (index < 0 || index >= _songs.length) return;
    _currentSongIndex = index;
    _songPosition = Duration.zero;
    songPositionNotifier.value = Duration.zero;
    _songDuration = Duration(seconds: _songs[index].durationSeconds);
    _isSongPlaying = true;
    _isSongBuffering = !_songs[index].isLocal;
    _exoUserPaused = false;
    _lastPlayError = null;
    _syncNotificationState();
    notifyListeners(); // 0ms instant optimistic UI response: track highlights & mini-player updates immediately!

    final scheduledSession = _playSessionId + 1;
    Future.microtask(() => _recordRecentlyPlayed(_songs[index]));
    Future.delayed(const Duration(seconds: 2), () {
      if (_playSessionId == scheduledSession) {
        unawaited(_prefetchSimilarRecommendations(_songs[index]));
      }
    });
    _broadcastSync('SELECT', 0);
    await _playCurrentSongWithCrossfade();
  }

  /// Flawless non-stop continuous auto-play:
  /// When Auto-Similar-Vibes is enabled and the queue reaches the end, seamlessly
  /// plays a recommended similar-vibe track instead of repeating the same song.
  Future<void> nextSong({bool isAutoAdvance = false}) async {
    if (_songs.isEmpty) return;
    if (!isAutoAdvance && _songPosition.inSeconds > 0 && _songPosition.inSeconds < 15) {
      _recordArtistTaste(currentSong.artist, -1);
    } else if (isAutoAdvance || _songPosition.inSeconds >= 60) {
      _recordArtistTaste(currentSong.artist, 2);
    }

    final atQueueEnd = !_isShuffle && _currentSongIndex >= _songs.length - 1;
    if (isAutoAdvance && _autoPlaySimilarVibes && (atQueueEnd || _songs.length == 1)) {
      final playedRec = await _playNextRecommendedTrack();
      if (playedRec) return;
    }

    if (_isShuffle) {
      _currentSongIndex = Random().nextInt(_songs.length);
    } else {
      _currentSongIndex = (_currentSongIndex + 1) % _songs.length;
    }
    await selectSong(_currentSongIndex);
  }

  Future<void> _recordRecentlyPlayed(SongItem song) async {
    if (song.id == 'empty' || song.title.trim().isEmpty) return;
    _recentlyPlayed.removeWhere(
      (s) => s.id == song.id || s.title.toLowerCase() == song.title.toLowerCase(),
    );
    _recentlyPlayed.insert(0, song);
    if (_recentlyPlayed.length > 20) {
      _recentlyPlayed.removeRange(20, _recentlyPlayed.length);
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'music_recently_played_v1',
        jsonEncode(_recentlyPlayed.map((s) => s.toJson()).toList()),
      );
    } catch (_) {}
  }

  Future<void> loadRecentlyPlayed() async {
    if (_recentlyPlayed.isNotEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('music_recently_played_v1');
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        _recentlyPlayed
          ..clear()
          ..addAll(
            decoded
                .whereType<Map>()
                .map((m) => SongItem.fromJson(Map<String, dynamic>.from(m))),
          );
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _prefetchSimilarRecommendations(SongItem seed) async {
    if (seed.id == 'empty' || _lastRecommendedSeedId == seed.id) return;
    _lastRecommendedSeedId = seed.id;
    try {
      final isPodcast = seed.durationSeconds >= 600 ||
          seed.title.toLowerCase().contains('sunday suspense') ||
          seed.title.toLowerCase().contains('podcast');
      final artist = seed.artist.split(RegExp(r'[,&•]')).first.trim();
      final query = isPodcast
          ? (artist.isNotEmpty && artist.toLowerCase() != 'youtube music'
              ? '$artist episode'
              : seed.title.split('|').first.trim())
          : (artist.isNotEmpty && artist.toLowerCase() != 'youtube music'
              ? '$artist top songs'
              : seed.title.split(RegExp(r'[|\-(]')).first.trim());
      final results = await YoutubeMusicService.instance.search(query);
      final recentTitles = _recentlyPlayed
          .map((s) => s.title.trim().toLowerCase())
          .toSet();
      recentTitles.add(seed.title.trim().toLowerCase());

      final filtered = results
          .where((t) => !recentTitles.contains(t.title.trim().toLowerCase()))
          .toList();
      _upNextRecommendations = isPodcast
          ? filtered.take(10).toList()
          : _curateDiverseTracks(filtered, limit: 12);
      notifyListeners();
    } catch (_) {}
  }

  Future<bool> _playNextRecommendedTrack() async {
    try {
      if (_upNextRecommendations.isEmpty && _songs.isNotEmpty) {
        await _prefetchSimilarRecommendations(currentSong);
      }
      if (_upNextRecommendations.isEmpty) return false;
      final nextTrack = _upNextRecommendations.removeAt(0);
      await playYoutubeTrack(nextTrack);
      return true;
    } catch (_) {
      return false;
    }
  }

  final Map<String, List<YoutubeTrack>> _categoryCache = {};

  /// Filters out 1-hour compilations/jukeboxes/podcasts and deduplicates repeated album covers.
  /// Sorts JioSaavn tracks first so music shelves play in <1s with clean square album art.
  List<YoutubeTrack> _curateDiverseTracks(List<YoutubeTrack> raw, {int limit = 12}) {
    final seenIds = <String>{};
    final seenThumbs = <String>{};
    final saavn = <YoutubeTrack>[];
    final others = <YoutubeTrack>[];

    for (final t in raw) {
      if (t.id.isEmpty || !seenIds.add(t.id)) continue;
      if (t.durationSeconds > 540) continue; // skip >9m mixes/podcasts
      final lower = t.title.toLowerCase();
      if (lower.contains('1 hour') ||
          lower.contains('non stop') ||
          lower.contains('non-stop') ||
          lower.contains('jukebox') ||
          lower.contains('sunday suspense') ||
          lower.contains('podcast') ||
          lower.contains('full episode') ||
          lower.contains('trending songs 202') ||
          lower.contains('mashup')) {
        continue;
      }
      if (t.id.startsWith('saavn_') || t.thumbnailUrl.contains('saavncdn.com')) {
        saavn.add(t);
      } else {
        others.add(t);
      }
    }

    final ranked = <YoutubeTrack>[...saavn, ...others];
    final out = <YoutubeTrack>[];
    final overflow = <YoutubeTrack>[];
    for (final t in ranked) {
      final thumbKey = t.thumbnailUrl.trim();
      if (thumbKey.isEmpty || seenThumbs.add(thumbKey)) {
        out.add(t);
        if (out.length >= limit) return out;
      } else {
        overflow.add(t);
      }
    }
    for (final t in overflow) {
      if (out.length >= limit) break;
      out.add(t);
    }
    return out;
  }

  /// Fetches diverse, curated tracks for any Discover/Explore station or mood category.
  Future<List<YoutubeTrack>> fetchCategoryTracks(String query, {bool forceRefresh = false}) async {
    final key = query.trim().toLowerCase();
    if (!forceRefresh && _categoryCache.containsKey(key) && _categoryCache[key]!.isNotEmpty) {
      return _categoryCache[key]!;
    }
    final raw = await YoutubeMusicService.instance.search(query).catchError((_) => <YoutubeTrack>[]);
    final curated = _curateDiverseTracks(raw, limit: 15);
    if (curated.isNotEmpty) {
      YoutubeMusicService.instance.prefetchStreamUrls(
        curated.take(3).map((t) => t.id),
      );
    }
    if (curated.isNotEmpty) {
      _categoryCache[key] = curated;
    }
    return curated;
  }

  /// Plays a track from a category list and queues the rest of the category into Auto-Up-Next.
  Future<void> playCategoryTrack(List<YoutubeTrack> categoryTracks, int startIndex) async {
    if (categoryTracks.isEmpty) return;
    final idx = startIndex.clamp(0, categoryTracks.length - 1);
    final remaining = <YoutubeTrack>[
      ...categoryTracks.sublist(idx + 1),
      ...categoryTracks.sublist(0, idx),
    ];
    _upNextRecommendations = remaining.take(14).toList();
    await playYoutubeTrack(categoryTracks[idx]);
  }

  /// Appends a category's tracks into the Up Next queue.
  void queueCategoryTracks(List<YoutubeTrack> categoryTracks) {
    if (categoryTracks.isEmpty) return;
    final existingIds = _upNextRecommendations.map((t) => t.id).toSet();
    for (final t in categoryTracks) {
      if (existingIds.add(t.id)) {
        _upNextRecommendations.add(t);
      }
    }
    notifyListeners();
  }

  void _hydrateCachedDiscoveryIfEmpty() {
    if (_trendingTracks.isNotEmpty) return;
    try {
      final raw = LocalCacheService.prefs.getString('cached_discovery_feed_v1');
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw);
      if (map is! Map) return;
      List<YoutubeTrack> parseList(String key) {
        final list = map[key];
        if (list is! List) return const [];
        return list
            .whereType<Map>()
            .map((e) => YoutubeTrack.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      _trendingTracks = parseList('trending');
      _popularHindiTracks = parseList('hindi');
      _popularEnglishTracks = parseList('english');
      _discoverMixTracks = parseList('mix');
      _podcastTracks = parseList('podcasts');
    } catch (_) {}
  }

  Future<void> loadDiscoveryFeed({bool forceRefresh = false}) async {
    unawaited(loadRecentlyPlayed());
    _hydrateCachedDiscoveryIfEmpty();
    if (_isDiscoveryLoading) return;
    if (!forceRefresh &&
        _trendingTracks.isNotEmpty &&
        _lastDiscoveryFetchedAt != null &&
        DateTime.now().difference(_lastDiscoveryFetchedAt!).inMinutes < 20) {
      return;
    }

    _isDiscoveryLoading = _trendingTracks.isEmpty;
    notifyListeners();
    try {
      final yt = YoutubeMusicService.instance;
      final now = DateTime.now();
      final daySeed = now.day + now.month * 31;
      final hour = now.hour;

      // Dynamic rotating trending + language + time-of-day queries seeded with user taste
      const trendingPool = [
        'Trending Hindi Romantic Songs 2026',
        'Top Bollywood Love Hits 2026',
        'Viral Indian Indie Songs 2026',
      ];
      const hindiPool = [
        'Arijit Singh Atif Aslam Jubin Nautiyal Hits',
        'Shreya Ghoshal Pritam Vishal Mishra Songs',
        'Darshan Raval Armaan Malik Mohit Chauhan',
      ];
      const englishPool = [
        'Ed Sheeran Taylor Swift Shawn Mendes Love',
        'Billie Eilish Coldplay Bruno Mars Acoustic',
        'The Weeknd Dua Lipa Lauv Chill Pop',
      ];
      final vibeQuery = (hour >= 6 && hour < 12)
          ? 'Morning Acoustic Chill Hindi Indie'
          : (hour >= 12 && hour < 17)
              ? 'Feel Good Indie Pop Hindi Songs'
              : (hour >= 17 && hour < 21)
                  ? 'Sunset Drive Bollywood Lo-Fi'
                  : 'Late Night Lofi Soulful Hindi';

      String tasteHindi = hindiPool[daySeed % hindiPool.length];
      final topArtist = _topTasteArtist();
      if (topArtist != null && topArtist.isNotEmpty) {
        tasteHindi = '$topArtist best songs';
      } else if (_recentlyPlayed.isNotEmpty) {
        final recent = _recentlyPlayed[daySeed % _recentlyPlayed.length];
        if (recent.artist.trim().isNotEmpty &&
            !recent.artist.toLowerCase().contains('youtube')) {
          tasteHindi = '${recent.artist.split(',').first.trim()} best songs';
        }
      }

      const podcastPool = [
        'Sunday Suspense Sherlock Holmes Mirchi Bangla',
        'Hindi Audio Story Podcast Mystery',
        'Sunday Suspense Classic Horror Thriller',
      ];
      final results = await Future.wait([
        yt.search(trendingPool[daySeed % trendingPool.length]).catchError((_) => <YoutubeTrack>[]),
        yt.search(tasteHindi).catchError((_) => <YoutubeTrack>[]),
        yt.search(hindiPool[(daySeed + 1) % hindiPool.length]).catchError((_) => <YoutubeTrack>[]),
        yt.search(englishPool[daySeed % englishPool.length]).catchError((_) => <YoutubeTrack>[]),
        yt.search(vibeQuery).catchError((_) => <YoutubeTrack>[]),
        yt.search(podcastPool[daySeed % podcastPool.length]).catchError((_) => <YoutubeTrack>[]),
      ]);

      final freshTrending = _curateDiverseTracks(results[0], limit: 12);
      final freshHindi = _curateDiverseTracks([...results[1], ...results[2]], limit: 12);
      final freshEnglish = _curateDiverseTracks(results[3], limit: 12);
      final freshMix = _curateDiverseTracks(results[4], limit: 12);
      final seenPod = <String>{};
      final freshPodcasts = results[5]
          .where((t) => t.id.isNotEmpty && seenPod.add(t.id) && (t.durationSeconds >= 600 || t.title.toLowerCase().contains('suspense') || t.title.toLowerCase().contains('story')))
          .take(10)
          .toList();

      if (freshTrending.isNotEmpty) {
        _trendingTracks = freshTrending;
        yt.prefetchStreamUrls(freshTrending.take(3).map((t) => t.id));
      }
      if (freshHindi.isNotEmpty) _popularHindiTracks = freshHindi;
      if (freshEnglish.isNotEmpty) _popularEnglishTracks = freshEnglish;
      if (freshMix.isNotEmpty) _discoverMixTracks = freshMix;
      if (freshPodcasts.isNotEmpty) _podcastTracks = freshPodcasts;
      _lastDiscoveryFetchedAt = DateTime.now();

      unawaited(LocalCacheService.prefs.setString(
        'cached_discovery_feed_v1',
        jsonEncode({
          'trending': _trendingTracks.map((t) => t.toJson()).toList(),
          'hindi': _popularHindiTracks.map((t) => t.toJson()).toList(),
          'english': _popularEnglishTracks.map((t) => t.toJson()).toList(),
          'mix': _discoverMixTracks.map((t) => t.toJson()).toList(),
          'podcasts': _podcastTracks.map((t) => t.toJson()).toList(),
        }),
      ));
    } catch (_) {}
    _isDiscoveryLoading = false;
    notifyListeners();
  }

  /// Plays a vibe/genre/station query immediately and pre-populates Auto-Up-Next with matching tracks.
  Future<void> playVibeStation(String query) async {
    try {
      final results = await fetchCategoryTracks(query);
      if (results.isEmpty) return;
      await playCategoryTrack(results, 0);
    } catch (_) {}
  }

  Future<void> prevSong() async {
    if (_songs.isEmpty) return;
    if (_songPosition.inSeconds > 3) {
      await seekSong(Duration.zero);
    } else {
      _currentSongIndex = (_currentSongIndex - 1 + _songs.length) % _songs.length;
      await selectSong(_currentSongIndex);
    }
  }

  Future<void> seekSong(Duration position) async {
    _songPosition = position;
    songPositionNotifier.value = position;
    notifyListeners();
    if (_useExoForCurrent) {
      await _jaPlayer.seek(position);
    } else {
      await _songPlayer.seek(position);
    }
    if (audioHandler != null && _isSongPlaying) {
      audioHandler!.updatePlaybackState(
        isPlaying: _isSongPlaying,
        position: position,
        duration: _songDuration,
      );
    }
    _broadcastSync('SEEK', position.inSeconds);
  }

  void toggleShuffle() {
    _isShuffle = !_isShuffle;
    notifyListeners();
  }

  void toggleRepeat() {
    _isRepeatOne = !_isRepeatOne;
    notifyListeners();
  }

  void toggleBackgroundPlayback() {
    _allowBackgroundPlayback = !_allowBackgroundPlayback;
    _syncNotificationState();
    notifyListeners();
  }

  /// High-speed robust song player start:
  /// - 0ms local file playback
  /// - Automatic validation of stream freshness BEFORE calling native player (eliminates 15s hang)
  /// - Asynchronous prefetch of upcoming track
  /// - Non-stop auto-skip on irrecoverable stream failure so music never stops
  Future<void> _playCurrentSongWithCrossfade() async {
    final sessionId = ++_playSessionId;
    // Immediately silence previous audio so the old track never keeps playing while the new one loads.
    unawaited(_jaPlayer.pause().catchError((_) {}));
    unawaited(_songPlayer.pause().catchError((_) {}));

    try {
      final song = currentSong;
      if (song.id == 'empty') return;

      // 1. Check local download & pre-buffer disk cache first (0ms latency, zero data)
      String? localPath = song.isLocal
          ? song.audioUrl
          : (MusicDownloadService.instance.getLocalFilePath(song.id) ??
              await AudioCacheService.getLocalSongCacheIfPresent(song.id));
      if (localPath != null && File(localPath).existsSync()) {
        if (sessionId != _playSessionId) return;
        _ensureJaListeners();
        _useExoForCurrent = true;
        _exoUserPaused = false;
        _exoCompletionFired = false;
        _isSongBuffering = false;
        _bufferingSongTitle = null;
        unawaited(_songPlayer.stop().catchError((_) {}));
        await _jaPlayer.setFilePath(localPath);
        await _jaPlayer.setVolume(1.0);
        if (_playbackSpeed != 1.0) {
          unawaited(_jaPlayer.setSpeed(_playbackSpeed).catchError((_) {}));
        }
        if (sessionId != _playSessionId || !_isSongPlaying) return;
        unawaited(_jaPlayer.play());
        _lastPlaybackMetrics = (
          trackId: song.id,
          source: 'local',
          resolveMs: 0,
          initMs: 0,
          totalMs: 0,
        );
        _isSongPlaying = true;
        _syncNotificationState();
        notifyListeners();
        _prefetchUpcomingTrack();
        return;
      }

      // 2. Validate remote audioUrl freshness (prevents 15s native MediaPlayer timeout freeze!)
      String playUrl = song.audioUrl;
      final bool needsFreshUrl = !YoutubeMusicService.isStreamFresh(playUrl);

      if (needsFreshUrl) {
        _isSongBuffering = true;
        _bufferingSongTitle = song.title;
        notifyListeners();

        final trackId = song.youtubeId ?? song.id;
        final isShortMusic = !trackId.startsWith('saavn_') &&
            song.title.isNotEmpty &&
            song.durationSeconds > 0 &&
            song.durationSeconds <= 480;
        final saavnFuture = isShortMusic
            ? YoutubeMusicService.instance
                .searchSaavnMatch(song.title, song.artist)
                .catchError((_) => null)
            : Future<YoutubeTrack?>.value(null);

        String? freshUrl;
        final ytFuture = YoutubeMusicService.instance.getAudioStreamUrl(
          trackId,
          preferLightAudio: song.durationSeconds >= 900,
        );
        if (isShortMusic) {
          // Race JioSaavn (fast progressive 320kbps AAC) vs YouTube — first valid URL wins!
          final completer = Completer<String?>();
          var remaining = 2;
          void onCandidate(String? u) {
            if (!completer.isCompleted && u != null && u.isNotEmpty) {
              completer.complete(u);
            }
          }
          ytFuture.then(onCandidate).catchError((_) {}).whenComplete(() {
            if (--remaining == 0 && !completer.isCompleted) completer.complete(null);
          });
          saavnFuture
              .then((t) => onCandidate(t?.audioStreamUrl))
              .catchError((_) {})
              .whenComplete(() {
            if (--remaining == 0 && !completer.isCompleted) completer.complete(null);
          });
          freshUrl = await completer.future.timeout(
            const Duration(seconds: 5),
            onTimeout: () => null,
          );
        } else {
          freshUrl = await ytFuture;
        }
        if (freshUrl == null || freshUrl.isEmpty) {
          final saavnMatch = await saavnFuture;
          if (saavnMatch != null &&
              saavnMatch.audioStreamUrl != null &&
              saavnMatch.audioStreamUrl!.isNotEmpty) {
            freshUrl = saavnMatch.audioStreamUrl;
          } else if (song.title.isNotEmpty) {
            try {
              final searchResults = await YoutubeMusicService.instance
                  .search('${song.title} ${song.artist}'.trim());
              for (final candidate in searchResults.take(2)) {
                final u = candidate.audioStreamUrl ??
                    await YoutubeMusicService.instance.getAudioStreamUrl(candidate.id);
                if (u != null && u.isNotEmpty) {
                  freshUrl = u;
                  break;
                }
              }
            } catch (_) {}
          }
        }

        if (sessionId != _playSessionId) return;

        if (freshUrl != null && freshUrl.isNotEmpty) {
          playUrl = freshUrl;
          final currentIdx = _currentSongIndex.clamp(0, _songs.length - 1);
          if (_songs.isNotEmpty && _songs[currentIdx].id == song.id) {
            _songs[currentIdx] = song.copyWith(audioUrl: playUrl);
          }
        } else {
          // Could not resolve stream URL for this track!
          _isSongBuffering = false;
          _bufferingSongTitle = null;
          _lastPlayError = 'Unable to stream "${song.title}". Auto-skipping to next...';
          notifyListeners();

          // Non-stop auto-play: skip to next track so music never stalls
          if (_songs.length > 1) {
            Future.delayed(const Duration(milliseconds: 600), () {
              if (sessionId == _playSessionId) {
                nextSong(isAutoAdvance: true);
              }
            });
          }
          return;
        }
      }

      if (sessionId != _playSessionId) return;

      if (playUrl.startsWith('http://') || playUrl.startsWith('https://')) {
        await _playWithExo(playUrl, sessionId);
      } else {
        _disposeExoPlayer();
        final targetSource = _resolveSource(playUrl, isLocal: false);
        await _songPlayer.setVolume(1.0);
        await _songPlayer.play(targetSource).timeout(const Duration(seconds: 7));
        if (_playbackSpeed != 1.0) {
          unawaited(_songPlayer.setPlaybackRate(_playbackSpeed).catchError((_) {}));
        }
      }
      if (playUrl.startsWith('http') && song.durationSeconds <= 900) {
        Future.delayed(const Duration(seconds: 3), () {
          if (sessionId == _playSessionId) {
            unawaited(AudioCacheService.cacheSongById(song.id, playUrl));
          }
        });
      }

      if (sessionId != _playSessionId) return;

      _isSongPlaying = true;
      _isSongBuffering = false;
      _bufferingSongTitle = null;
      _lastPlayError = null;
      _syncNotificationState();
      notifyListeners();

      // Trigger background prefetch of next track for zero-delay auto-advance
      _prefetchUpcomingTrack();
    } catch (e) {
      debugPrint('[AudioProvider] Play error: $e, attempting stream URL recovery');
      if (sessionId != _playSessionId) return;

      try {
        final song = currentSong;
        final trackId = song.youtubeId ?? song.id;
        String? freshUrl = await YoutubeMusicService.instance.getAudioStreamUrl(
          trackId,
          forceRefresh: true,
        );
        if ((freshUrl == null || freshUrl.isEmpty) && song.title.isNotEmpty) {
          final saavnMatch = await YoutubeMusicService.instance
              .searchSaavnMatch(song.title, song.artist);
          freshUrl = saavnMatch?.audioStreamUrl;
        }

        if (sessionId != _playSessionId) return;

        if (freshUrl != null && freshUrl.isNotEmpty) {
          final currentIdx = _currentSongIndex.clamp(0, _songs.length - 1);
          if (_songs.isNotEmpty && _songs[currentIdx].id == song.id) {
            _songs[currentIdx] = song.copyWith(audioUrl: freshUrl);
          }
          if (freshUrl.startsWith('http://') || freshUrl.startsWith('https://')) {
            await _playWithExo(freshUrl, sessionId);
          } else {
            _disposeExoPlayer();
            await _songPlayer.setVolume(1.0);
            await _songPlayer
                .play(UrlSource(freshUrl))
                .timeout(const Duration(seconds: 7));
          }

          if (sessionId != _playSessionId) return;

          _isSongPlaying = true;
          _isSongBuffering = false;
          _bufferingSongTitle = null;
          _lastPlayError = null;
          _syncNotificationState();
          notifyListeners();
          _prefetchUpcomingTrack();
          return;
        }
      } catch (err) {
        debugPrint('[AudioProvider] Direct play fallback error: $err');
      }

      _isSongBuffering = false;
      _bufferingSongTitle = null;
      _lastPlayError = 'Stream interrupted. Moving to next track...';
      notifyListeners();

      // Seamless non-stop auto-advance on error
      if (_songs.length > 1) {
        Future.delayed(const Duration(milliseconds: 600), () {
          if (sessionId == _playSessionId) {
            nextSong(isAutoAdvance: true);
          }
        });
      }
    }
  }

  Future<void> playNextWithCrossfade() async {
    await nextSong();
  }

  void addCustomSong(SongItem song) {
    _deletedSongIds.remove(song.id);
    LocalCacheService.setCachedDeletedSongIds(_deletedSongIds.toList());
    _songs.add(song);
    _persistSongs();
    notifyListeners();
  }

  Future<void> deleteSong(String id) async {
    // 1. Permanently record this song ID as deleted so it NEVER reappears on app reopen
    _deletedSongIds.add(id);
    await LocalCacheService.setCachedDeletedSongIds(_deletedSongIds.toList());

    // 2. Remove from active memory list
    final idx = _songs.indexWhere((s) => s.id == id);
    if (idx != -1) {
      final wasPlayingThis = _isSongPlaying && _currentSongIndex == idx;
      if (wasPlayingThis) {
        await pauseSong();
      }
      _songs.removeAt(idx);
      if (_songs.isEmpty) {
        _currentSongIndex = 0;
        _isSongPlaying = false;
        await _songPlayer.stop();
      } else if (_currentSongIndex >= _songs.length) {
        _currentSongIndex = _songs.length - 1;
      }
      await _persistSongs();

      // Remove deleted song from all playlists
      bool playlistsChanged = false;
      for (final pl in _playlists) {
        if (pl.songIds.remove(id)) {
          playlistsChanged = true;
        }
      }
      if (playlistsChanged) {
        _savePlaylistsLocally();
      }

      notifyListeners();
    }
  }

  Future<void> _persistSongs() async {
    try {
      final list = _songs.map((s) => s.toJson()).toList();
      await LocalCacheService.setCachedSongs(list);

      if (_syncSpaceId.isNotEmpty) {
        // 1. Firebase Firestore sync
        await FirebaseService.saveNestedFeatureField(
          _syncSpaceId,
          'music',
          'songs',
          list,
          rootDefaults: {'songs': list, 'deleted_ids': _deletedSongIds.toList()},
        );
        await FirebaseService.saveNestedFeatureField(
          _syncSpaceId,
          'music',
          'deleted_ids',
          _deletedSongIds.toList(),
        );

        // 2. Supabase app_content sync (guarantees survival across re-logins)
        await SupabaseService.upsertAppContent('music_$_syncSpaceId', {
          'songs': list,
          'deleted_ids': _deletedSongIds.toList(),
          'updated_at': DateTime.now().toIso8601String(),
        });

        // 3. Supabase Realtime broadcast to partner
        await SupabaseService.broadcastEvent(
          spaceId: _syncSpaceId,
          eventType: 'MUSIC_UPDATE',
          payload: {
            'songs': list,
            'deleted_ids': _deletedSongIds.toList(),
          },
        );
      }
    } catch (_) {}
  }

  void _mergePlaylists(List<PlaylistItem> incoming) {
    final merged = <String, PlaylistItem>{};
    for (final p in _playlists) {
      merged[p.id] = p;
    }
    for (final p in incoming) {
      final existing = merged[p.id];
      if (existing != null) {
        final combinedSongs = <String>{...existing.songIds, ...p.songIds}.toList();
        merged[p.id] = PlaylistItem(
          id: p.id,
          title: p.title.isNotEmpty ? p.title : existing.title,
          coverColor: p.coverColor,
          songIds: combinedSongs,
        );
      } else {
        merged[p.id] = p;
      }
    }
    final sanitized = _sanitizePlaylists(merged.values.toList());
    _playlists
      ..clear()
      ..addAll(sanitized);
    LocalCacheService.setCachedPlaylists(_playlists.map((p) => p.toJson()).toList());
    notifyListeners();
  }

  void _applySongsPayload(Map<String, dynamic> data) {
    bool hasChanges = false;
    if (data['deleted_ids'] is List) {
      final del = List<String>.from(data['deleted_ids'] as List);
      _deletedSongIds.addAll(del);
      LocalCacheService.setCachedDeletedSongIds(_deletedSongIds.toList());
      final beforeCount = _songs.length;
      _songs.removeWhere((s) => _deletedSongIds.contains(s.id));
      if (_songs.length != beforeCount) hasChanges = true;
    }
    if (data['songs'] is List) {
      final list = (data['songs'] as List)
          .map((e) => SongItem.fromJson(Map<String, dynamic>.from(e as Map)))
          .where((s) => !_deletedSongIds.contains(s.id))
          .toList();
      if (list.isNotEmpty || _songs.isNotEmpty) {
        _songs = _deduplicateSongs([...list, ..._songs])
            .where((s) => !_deletedSongIds.contains(s.id))
            .toList();
        LocalCacheService.setCachedSongs(_songs.map((s) => s.toJson()).toList());
        hasChanges = true;
      }
    }
    if (hasChanges) {
      if (_songs.isEmpty) {
        _currentSongIndex = 0;
        _isSongPlaying = false;
      } else if (_currentSongIndex >= _songs.length) {
        _currentSongIndex = _songs.length - 1;
      }
      notifyListeners();
    }
  }

  void initMusicSync(String spaceId, {String? userId}) {
    if (spaceId.isEmpty) return;
    _syncSpaceId = spaceId;
    if (userId != null && userId.isNotEmpty) {
      _syncUserId = userId;
    }

    // 1. Fast fetch from Supabase app_content for playlists, songs, and favorites
    try {
      final client = SupabaseService.client;
      if (client != null) {
        // Fetch playlists from Supabase
        client
            .from('app_content')
            .select('content')
            .eq('id', 'playlists_$spaceId')
            .maybeSingle()
            .then((res) {
          if (res != null && res['content'] != null && res['content'] is Map) {
            final data = Map<String, dynamic>.from(res['content'] as Map);
            final list = data['playlists'] as List<dynamic>?;
            if (list != null && list.isNotEmpty) {
              final incoming = list.map((e) => PlaylistItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
              _mergePlaylists(incoming);
            }
          }
        });

        // Fetch music tracks from Supabase
        client
            .from('app_content')
            .select('content')
            .eq('id', 'music_$spaceId')
            .maybeSingle()
            .then((res) {
          if (res != null && res['content'] != null && res['content'] is Map) {
            _applySongsPayload(Map<String, dynamic>.from(res['content'] as Map));
          }
        });

        // Fetch favorite song IDs from Supabase
        client
            .from('app_content')
            .select('content')
            .eq('id', 'favorite_songs_$spaceId')
            .maybeSingle()
            .then((res) {
          if (res != null && res['content'] != null && res['content'] is Map) {
            final data = Map<String, dynamic>.from(res['content'] as Map);
            if (data['favorites'] is List) {
              final favs = List<String>.from(data['favorites'] as List);
              _favoriteSongIds.addAll(favs);
              LocalCacheService.prefs.setStringList('favorite_song_ids', _favoriteSongIds.toList());
              notifyListeners();
            }
          }
        });
      }
    } catch (_) {}

    // 2. Realtime listener for cross-device updates
    SupabaseService.setMusicSyncListener(
      onPlaylistsUpdate: (data) {
        final list = data['playlists'] as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          final incoming = list.map((e) => PlaylistItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
          _mergePlaylists(incoming);
        }
      },
      onMusicUpdate: (data) {
        _applySongsPayload(data);
      },
      onMusicPlayback: (payload) {
        handlePlaybackSyncPayload(payload);
      },
    );

    // 3. Fallback Firestore streams
    _musicCloudSub?.cancel();
    _musicCloudSub = FirebaseService.streamFeatureDoc(spaceId, 'music').listen((snap) {
      if (snap.exists && snap.data() != null) {
        _applySongsPayload(snap.data()!);
      }
    });

    // Realtime stream for playlists from Firebase
    _playlistFirebaseSub?.cancel();
    _playlistFirebaseSub = FirebaseService.streamFeatureDoc(spaceId, 'playlists').listen((snap) {
      if (snap.exists && snap.data() != null) {
        final list = snap.data()!['playlists'] as List<dynamic>?;
        if (list != null && list.isNotEmpty) {
          final incoming = list.map((e) => PlaylistItem.fromJson(Map<String, dynamic>.from(e as Map))).toList();
          _mergePlaylists(incoming);
        }
      }
    });
  }

  // -------------------------------------------------------------
  // PLAYLIST MANAGEMENT
  // -------------------------------------------------------------
  void _savePlaylistsLocally() {
    try {
      LocalCacheService.setCachedPlaylists(_playlists.map((p) => p.toJson()).toList());
      if (_syncSpaceId.isNotEmpty) {
        // 1. Firebase Firestore sync
        FirebaseService.saveFeatureDoc(_syncSpaceId, 'playlists', {
          'playlists': _playlists.map((p) => p.toJson()).toList(),
          'updated_at': DateTime.now().toIso8601String(),
        });
        // 2. Supabase app_content sync (survives re-logins)
        SupabaseService.upsertAppContent('playlists_$_syncSpaceId', {
          'playlists': _playlists.map((p) => p.toJson()).toList(),
          'updated_at': DateTime.now().toIso8601String(),
        });
        // 3. Supabase Realtime broadcast to partner
        SupabaseService.broadcastEvent(
          spaceId: _syncSpaceId,
          eventType: 'PLAYLISTS_UPDATE',
          payload: {
            'playlists': _playlists.map((p) => p.toJson()).toList(),
          },
        );
      }
    } catch (_) {}
  }

  PlaylistItem createPlaylist(String title, List<String> songIds, {Color? coverColor}) {
    final pl = PlaylistItem(
      id: 'pl_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      coverColor: coverColor ?? const Color(0xFF2DD4BF),
      songIds: songIds,
    );
    _playlists.add(pl);
    _savePlaylistsLocally();
    notifyListeners();
    return pl;
  }

  void deletePlaylist(String id) {
    _playlists.removeWhere((p) => p.id == id);
    _savePlaylistsLocally();
    notifyListeners();
  }

  void addSongToPlaylist(String playlistId, String songId) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx != -1) {
      if (!_playlists[idx].songIds.contains(songId)) {
        _playlists[idx].songIds.add(songId);
        _savePlaylistsLocally();
        notifyListeners();
      }
    }
  }

  void removeSongFromPlaylist(String playlistId, String songId) {
    final idx = _playlists.indexWhere((p) => p.id == playlistId);
    if (idx != -1) {
      _playlists[idx].songIds.removeWhere((id) => id == songId);
      _savePlaylistsLocally();
      notifyListeners();
    }
  }

  /// Add YouTube Track directly to existing playlist
  void addYoutubeTrackToPlaylist(String playlistId, YoutubeTrack track) {
    final song = SongItem(
      id: track.id,
      youtubeId: track.id,
      title: track.title,
      artist: track.artist,
      durationSeconds: track.durationSeconds,
      audioUrl: track.audioStreamUrl ?? '',
      coverColor: const Color(0xFFD97706),
      isLocal: false,
      addedBy: 'Sanctuary Audio',
      thumbnailUrl: track.thumbnailUrl,
    );

    final existingIdx = _songs.indexWhere((s) =>
        s.id == song.id ||
        (s.youtubeId != null && s.youtubeId == song.id) ||
        (s.title.trim().toLowerCase() == song.title.trim().toLowerCase() &&
            s.artist.trim().toLowerCase() == song.artist.trim().toLowerCase()));

    if (existingIdx == -1) {
      _songs.add(song);
      _persistSongs();
    } else {
      _songs[existingIdx] = song;
    }

    addSongToPlaylist(playlistId, song.id);
  }

  /// Plays a playlist starting directly from a specific tapped song index
  Future<void> playSongFromPlaylist(PlaylistItem playlist, int playlistIndex) async {
    final playlistSongs = <SongItem>[];
    for (final sid in playlist.songIds) {
      final s = _songs.where((x) => x.id == sid || (x.youtubeId != null && x.youtubeId == sid)).toList();
      if (s.isNotEmpty) playlistSongs.add(s.first);
    }
    if (playlistSongs.isEmpty || playlistIndex < 0 || playlistIndex >= playlistSongs.length) return;

    for (final s in playlistSongs) {
      _songs.removeWhere((x) => x.id == s.id);
    }
    _songs.insertAll(0, playlistSongs);
    _persistSongs();
    await selectSong(playlistIndex);
  }

  /// Add YouTube Track directly to shared/local playback queue
  void queueYoutubeTrack(YoutubeTrack track) {
    final song = SongItem(
      id: track.id,
      youtubeId: track.id,
      title: track.title,
      artist: track.artist,
      durationSeconds: track.durationSeconds,
      audioUrl: track.audioStreamUrl ?? '',
      coverColor: const Color(0xFFD97706),
      isLocal: false,
      addedBy: 'Shared Queue',
      thumbnailUrl: track.thumbnailUrl,
    );

    final existingIdx = _songs.indexWhere((s) => s.id == song.id || s.youtubeId == song.id);
    if (existingIdx != -1) {
      _songs.removeAt(existingIdx);
    }
    final insertIdx = (_currentSongIndex + 1).clamp(0, _songs.length);
    _songs.insert(insertIdx, song);
    _persistSongs();
    notifyListeners();

    // Broadcast queue addition to partner in Listen Together
    if (_isListenTogetherActive && _syncChannel != null) {
      final payload = {
        'type': 'QUEUE_ADD',
        'songId': song.id,
        'youtubeId': song.youtubeId,
        'title': song.title,
        'artist': song.artist,
        'durationSeconds': song.durationSeconds,
        'thumbnailUrl': song.thumbnailUrl,
        'audioUrl': song.audioUrl,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      _syncChannel!.sendBroadcastMessage(
        event: 'playback_update',
        payload: payload,
      );
      _syncChannel!.sendBroadcastMessage(
        event: 'playback_sync',
        payload: payload,
      );
    }
  }

  /// Play an entire playlist from the beginning
  Future<void> playPlaylist(PlaylistItem playlist) async {
    if (playlist.songIds.isEmpty) return;
    final playlistSongs = <SongItem>[];
    for (final sid in playlist.songIds) {
      final s = _songs.where((x) => x.id == sid || (x.youtubeId != null && x.youtubeId == sid)).toList();
      if (s.isNotEmpty) playlistSongs.add(s.first);
    }
    if (playlistSongs.isEmpty) return;

    for (final s in playlistSongs) {
      _songs.removeWhere((x) => x.id == s.id);
    }
    _songs.insertAll(0, playlistSongs);
    _persistSongs();
    await selectSong(0);
  }

  /// Add all songs from a playlist into the upcoming queue
  void queuePlaylist(PlaylistItem playlist) {
    if (playlist.songIds.isEmpty) return;
    final playlistSongs = <SongItem>[];
    for (final sid in playlist.songIds) {
      final s = _songs.where((x) => x.id == sid || (x.youtubeId != null && x.youtubeId == sid)).toList();
      if (s.isNotEmpty) playlistSongs.add(s.first);
    }
    if (playlistSongs.isEmpty) return;

    int insertIdx = _currentSongIndex + 1;
    for (final song in playlistSongs) {
      _songs.removeWhere((x) => x.id == song.id && _songs.indexOf(x) > _currentSongIndex);
      _songs.insert(insertIdx, song);
      insertIdx++;

      if (_isListenTogetherActive && _syncChannel != null) {
        final payload = {
          'type': 'QUEUE_ADD',
          'songId': song.id,
          'youtubeId': song.youtubeId,
          'title': song.title,
          'artist': song.artist,
          'durationSeconds': song.durationSeconds,
          'thumbnailUrl': song.thumbnailUrl,
          'audioUrl': song.audioUrl,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
        _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
      }
    }
    _persistSongs();
    notifyListeners();
  }

  /// Reorder an upcoming song in the queue (indices are 0-based after currentSong).
  void reorderUpcomingQueue(int oldUpcomingIdx, int newUpcomingIdx) {
    final base = _currentSongIndex + 1;
    final fromIdx = base + oldUpcomingIdx;
    var toIdx = base + newUpcomingIdx;
    if (fromIdx < base || fromIdx >= _songs.length) return;
    if (newUpcomingIdx > oldUpcomingIdx) toIdx--;
    toIdx = toIdx.clamp(base, _songs.length - 1);
    if (fromIdx == toIdx) return;
    final item = _songs.removeAt(fromIdx);
    _songs.insert(toIdx, item);
    _persistSongs();
    notifyListeners();
  }

  void startSleepTimer(Duration duration) {
    _sleepTimer?.cancel();
    _sleepAtEndOfTrack = false;
    _sleepTimerRemaining = duration;
    notifyListeners();
    _sleepTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_sleepTimerRemaining == null) {
        t.cancel();
        return;
      }
      final next = _sleepTimerRemaining! - const Duration(seconds: 1);
      if (next.inSeconds <= 0) {
        t.cancel();
        _sleepTimerRemaining = null;
        if (_isSongPlaying) {
          pauseSong();
        }
        if (_isAtmospherePlaying) {
          pauseAtmosphere();
        }
        notifyListeners();
      } else {
        _sleepTimerRemaining = next;
        notifyListeners();
      }
    });
  }

  void setSleepAtEndOfTrack() {
    _sleepTimer?.cancel();
    _sleepTimerRemaining = null;
    _sleepAtEndOfTrack = true;
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    _sleepTimerRemaining = null;
    _sleepAtEndOfTrack = false;
    notifyListeners();
  }

  /// Remove a song from the upcoming queue by index (0 is next song)
  void removeSongFromUpcoming(int queueIndex) {
    final targetIndex = _currentSongIndex + 1 + queueIndex;
    if (targetIndex >= 0 && targetIndex < _songs.length) {
      final removed = _songs.removeAt(targetIndex);
      _persistSongs();
      notifyListeners();

      if (_isListenTogetherActive && _syncChannel != null) {
        final payload = {
          'type': 'QUEUE_REMOVE',
          'songId': removed.id,
          'youtubeId': removed.youtubeId,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
        _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
      }
    }
  }

  /// Remove a song from sanctuary library/queue by its ID
  void removeSong(String songId) {
    final idx = _songs.indexWhere((s) => s.id == songId || (s.youtubeId != null && s.youtubeId == songId));
    if (idx != -1) {
      if (idx == _currentSongIndex && _songs.length > 1) {
        nextSong();
      }
      final removed = _songs.removeAt(idx);
      if (idx < _currentSongIndex) {
        _currentSongIndex = (_currentSongIndex - 1).clamp(0, _songs.length - 1);
      }
      _persistSongs();
      notifyListeners();

      if (_isListenTogetherActive && _syncChannel != null) {
        final payload = {
          'type': 'QUEUE_REMOVE',
          'songId': removed.id,
          'youtubeId': removed.youtubeId,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
        _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
      }
    }
  }

  /// Clear all upcoming songs in the queue
  void clearUpcomingQueue() {
    if (_songs.length > _currentSongIndex + 1) {
      _songs.removeRange(_currentSongIndex + 1, _songs.length);
      _persistSongs();
      notifyListeners();

      if (_isListenTogetherActive && _syncChannel != null) {
        final payload = {
          'type': 'QUEUE_CLEAR',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        };
        _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
        _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
      }
    }
  }

  /// Insert song directly after the current song so it plays next
  void playNext(SongItem song) {
    final existingIdx = _songs.indexWhere((s) => s.id == song.id || (s.youtubeId != null && s.youtubeId == song.youtubeId));
    if (existingIdx != -1) {
      if (existingIdx == _currentSongIndex) return;
      _songs.removeAt(existingIdx);
      if (existingIdx < _currentSongIndex) {
        _currentSongIndex--;
      }
    }
    final insertIdx = (_currentSongIndex + 1).clamp(0, _songs.length);
    _songs.insert(insertIdx, song);
    _persistSongs();
    notifyListeners();

    if (_isListenTogetherActive && _syncChannel != null) {
      final payload = {
        'type': 'QUEUE_ADD',
        'songId': song.id,
        'youtubeId': song.youtubeId,
        'title': song.title,
        'artist': song.artist,
        'durationSeconds': song.durationSeconds,
        'thumbnailUrl': song.thumbnailUrl,
        'audioUrl': song.audioUrl,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
      _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
    }
  }

  /// Add song to the end of the upcoming queue
  void queueSongItem(SongItem song) {
    final existingIdx = _songs.indexWhere((s) => s.id == song.id || (s.youtubeId != null && s.youtubeId == song.youtubeId));
    if (existingIdx != -1) {
      if (existingIdx == _currentSongIndex) return;
      _songs.removeAt(existingIdx);
      if (existingIdx < _currentSongIndex) {
        _currentSongIndex--;
      }
    }
    _songs.add(song);
    _persistSongs();
    notifyListeners();

    if (_isListenTogetherActive && _syncChannel != null) {
      final payload = {
        'type': 'QUEUE_ADD',
        'songId': song.id,
        'youtubeId': song.youtubeId,
        'title': song.title,
        'artist': song.artist,
        'durationSeconds': song.durationSeconds,
        'thumbnailUrl': song.thumbnailUrl,
        'audioUrl': song.audioUrl,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
      _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
    }
  }

  // -------------------------------------------------------------
  // ATMOSPHERE SOUNDSCAPES MULTI-STEM MIXER & SMART DUCKING
  // -------------------------------------------------------------
  Future<void> toggleAtmospherePlay() async {
    if (_isAtmospherePlaying) {
      await pauseAtmosphere();
    } else {
      await resumeAtmosphere();
    }
  }

  /// Smart Ducking: When a song is playing, atmosphere sound automatically ducks to 25% volume.
  /// When song pauses, atmosphere sound smoothly returns to 100% of set volume.
  void _applyAtmosphereVolumes() {
    final duckFactor = (_isSongPlaying && _isAtmospherePlaying) ? 0.25 : 1.0;

    for (final stemId in _atmosphereStems.keys) {
      final stem = _atmosphereStems[stemId]!;
      final player = _stemPlayers[stemId]!;
      final effectiveVolume = stem.volume * _masterAtmosphereVolume * duckFactor;

      if (effectiveVolume > 0.01 && _isAtmospherePlaying) {
        try {
          player.setVolume(effectiveVolume);
          if (player.state != PlayerState.playing) {
            player.play(_resolveSource(stem.audioUrl));
          }
        } catch (e) {
          debugPrint('Error playing stem $stemId: $e');
        }
      } else {
        if (player.state == PlayerState.playing) {
          player.pause();
        }
      }
    }
  }

  Future<void> resumeAtmosphere() async {
    _isAtmospherePlaying = true;
    notifyListeners();
    _applyAtmosphereVolumes();
  }

  Future<void> pauseAtmosphere() async {
    _isAtmospherePlaying = false;
    notifyListeners();

    for (final player in _stemPlayers.values) {
      try {
        await player.pause();
      } catch (_) {}
    }
  }

  void setStemVolume(String stemId, double volume) {
    final stem = _atmosphereStems[stemId];
    if (stem == null) return;

    stem.volume = volume.clamp(0.0, 1.0);
    _activePreset = 'Custom';
    notifyListeners();

    if (_isAtmospherePlaying) {
      _applyAtmosphereVolumes();
    }
  }

  void setMasterVolume(double volume) {
    _masterAtmosphereVolume = volume.clamp(0.0, 1.0);
    notifyListeners();

    if (_isAtmospherePlaying) {
      _applyAtmosphereVolumes();
    }
  }

  void applyPreset(String preset) {
    _activePreset = preset;
    switch (preset) {
      case 'Calm':
        _atmosphereStems['rain']!.volume = 0.70;
        _atmosphereStems['birds']!.volume = 0.30;
        _atmosphereStems['wind']!.volume = 0.20;
        _atmosphereStems['ocean']!.volume = 0.0;
        _atmosphereStems['fire']!.volume = 0.0;
        break;
      case 'Soft':
        _atmosphereStems['rain']!.volume = 0.40;
        _atmosphereStems['birds']!.volume = 0.50;
        _atmosphereStems['wind']!.volume = 0.10;
        _atmosphereStems['ocean']!.volume = 0.0;
        _atmosphereStems['fire']!.volume = 0.0;
        break;
      case 'Peace':
        _atmosphereStems['rain']!.volume = 0.20;
        _atmosphereStems['birds']!.volume = 0.20;
        _atmosphereStems['wind']!.volume = 0.30;
        _atmosphereStems['ocean']!.volume = 0.50;
        _atmosphereStems['fire']!.volume = 0.0;
        break;
      case 'Deep sleep':
        _atmosphereStems['rain']!.volume = 0.80;
        _atmosphereStems['birds']!.volume = 0.0;
        _atmosphereStems['wind']!.volume = 0.20;
        _atmosphereStems['ocean']!.volume = 0.0;
        _atmosphereStems['fire']!.volume = 0.30;
        break;
      case 'Auto mix':
        _atmosphereStems['rain']!.volume = 0.50;
        _atmosphereStems['birds']!.volume = 0.40;
        _atmosphereStems['wind']!.volume = 0.30;
        _atmosphereStems['ocean']!.volume = 0.20;
        _atmosphereStems['fire']!.volume = 0.15;
        break;
    }
    notifyListeners();

    if (_isAtmospherePlaying) {
      _applyAtmosphereVolumes();
    }
  }

  /// Called when user leaves the app: strictly stop atmosphere natural sounds!
  void stopAtmosphereOnExit() {
    pauseAtmosphere();
  }

  // -------------------------------------------------------------
  // LISTEN TOGETHER (REALTIME SUPABASE BROADCAST)
  // -------------------------------------------------------------
  Future<void> sendListenInvite(
    String spaceId, {
    String? userId,
    String? nickname,
  }) async {
    await SupabaseService.broadcastEvent(
      spaceId: spaceId,
      eventType: 'LISTEN_INVITE',
      payload: {
        'senderId': userId ?? _syncUserId ?? '',
        'senderNickname': nickname ?? 'Your Partner',
        'songTitle': currentSong.title,
        'artist': currentSong.artist,
      },
    );
  }

  void startListenTogether(String spaceId, {String? userId, String? nickname}) {
    _isListenTogetherActive = true;
    _syncSpaceId = spaceId;
    if (userId != null && userId.isNotEmpty) {
      _syncUserId = userId;
    }
    _lastHandledSyncEventId = null;
    notifyListeners();

    try {
      _syncChannel?.unsubscribe();
      final supabase = Supabase.instance.client;
      _syncChannel = supabase.channel('music_sync_$spaceId');

      // Broadcast listen together invitation to partner
      sendListenInvite(spaceId, userId: userId, nickname: nickname);

      _syncChannel!.onBroadcast(
        event: 'playback_update',
        callback: (payload) => handlePlaybackSyncPayload(Map<String, dynamic>.from(payload)),
      );
      _syncChannel!.onBroadcast(
        event: 'playback_sync',
        callback: (payload) => handlePlaybackSyncPayload(Map<String, dynamic>.from(payload)),
      );
      _syncChannel!.subscribe((status, error) {
        if (status == RealtimeSubscribeStatus.subscribed) {
          _broadcastSync('SYNC_REQUEST', _songPosition.inSeconds);
        }
      });
    } catch (_) {}
  }

  Future<void> handlePlaybackSyncPayload(Map<String, dynamic> payload) async {
    final senderId = payload['senderId']?.toString() ?? '';
    if (_syncUserId.isNotEmpty && senderId.isNotEmpty && senderId == _syncUserId) {
      return;
    }
    final eventId = payload['eventId']?.toString();
    if (eventId != null && eventId.isNotEmpty) {
      if (eventId == _lastHandledSyncEventId) return;
      _lastHandledSyncEventId = eventId;
    }

    final type = payload['type'] as String?;

    if (type == 'CONTROL_MODE') {
      final mode = payload['mode']?.toString() ?? 'both';
      final senderId = payload['senderId']?.toString();
      _remoteControlHostUid = mode == 'me' ? senderId : null;
      notifyListeners();
      return;
    }

    if (type == 'REACTION') {
      final emoji = payload['emoji']?.toString() ?? '❤️';
      _reactionSeq++;
      roomReactionNotifier.value = (emoji: emoji, seq: _reactionSeq);
      return;
    }

    // Partner just joined Listen Together and asked for current playback state
    if (type == 'SYNC_REQUEST') {
      if (_songs.isNotEmpty && currentSong.id != 'empty' && _isSongPlaying) {
        _broadcastSync('PLAY', _songPosition.inSeconds);
      }
      return;
    }

    final songId = payload['songId'] as String?;
    final youtubeId = payload['youtubeId'] as String?;
    final title = payload['title'] as String?;
    final artist = payload['artist'] as String?;
    final remoteAudioUrl = payload['audioUrl'] as String?;
    final durationSec = payload['durationSeconds'] as int? ?? 180;
    final thumb = payload['thumbnailUrl'] as String?;
    final rawPositionSec = (payload['positionSec'] as num?)?.toInt();
    final sentAtMs = (payload['timestamp'] as num?)?.toInt();
    final int? positionSec = (rawPositionSec != null &&
            (type == 'PLAY' || type == 'SELECT') &&
            sentAtMs != null &&
            sentAtMs > 0)
        ? rawPositionSec +
            ((DateTime.now().millisecondsSinceEpoch - sentAtMs) / 1000)
                .round()
                .clamp(0, 8)
        : rawPositionSec;

    // Handle Partner Shared Queue Insertion
    if (type == 'QUEUE_ADD') {
      final qSong = SongItem(
        id: songId ?? 'sync_${DateTime.now().millisecondsSinceEpoch}',
        youtubeId: youtubeId,
        title: title ?? 'Queued Track',
        artist: artist ?? 'Partner Queue',
        durationSeconds: durationSec,
        audioUrl: remoteAudioUrl ?? '',
        coverColor: const Color(0xFFD97706),
        isLocal: false,
        addedBy: 'Partner Queue',
        thumbnailUrl: thumb,
      );
      final existing = _songs.indexWhere((s) => s.id == qSong.id || (s.youtubeId != null && s.youtubeId == qSong.youtubeId));
      if (existing != -1) {
        _songs.removeAt(existing);
      }
      final insertIdx = (_currentSongIndex + 1).clamp(0, _songs.length);
      _songs.insert(insertIdx, qSong);
      notifyListeners();
      return;
    }

    // Handle Partner Shared Queue Removal
    if (type == 'QUEUE_REMOVE') {
      if (songId != null || youtubeId != null) {
        final idx = _songs.indexWhere((s) =>
            (songId != null && s.id == songId) ||
            (youtubeId != null && s.youtubeId == youtubeId));
        if (idx != -1 && idx != _currentSongIndex) {
          if (idx < _currentSongIndex) {
            _currentSongIndex = (_currentSongIndex - 1).clamp(0, _songs.length - 1);
          }
          _songs.removeAt(idx);
          notifyListeners();
        }
      }
      return;
    }

    // Handle Partner Shared Queue Clear
    if (type == 'QUEUE_CLEAR') {
      if (_songs.length > _currentSongIndex + 1) {
        _songs.removeRange(_currentSongIndex + 1, _songs.length);
        notifyListeners();
      }
      return;
    }

    // 1. Locate matching song in current partner's playlist
    int matchIdx = -1;
    if (songId != null) {
      matchIdx = _songs.indexWhere((s) => s.id == songId || (s.youtubeId != null && s.youtubeId == songId));
    }
    if (matchIdx == -1 && youtubeId != null) {
      matchIdx = _songs.indexWhere((s) => s.id == youtubeId || s.youtubeId == youtubeId);
    }
    if (matchIdx == -1 && title != null) {
      matchIdx = _songs.indexWhere((s) => s.title.toLowerCase() == title.toLowerCase());
    }

    // If not found in playlist, dynamically add it
    if (matchIdx == -1 && title != null) {
      String resolvedUrl = remoteAudioUrl ?? '';
      bool resolvedIsLocal = false;

      // Check if partner already has it downloaded locally
      if (youtubeId != null) {
        final local = MusicDownloadService.instance.getLocalFilePath(youtubeId);
        if (local != null && File(local).existsSync()) {
          resolvedUrl = local;
          resolvedIsLocal = true;
        }
      }

      final syncedSong = SongItem(
        id: songId ?? 'sync_${DateTime.now().millisecondsSinceEpoch}',
        youtubeId: youtubeId,
        title: title,
        artist: artist ?? 'Partner Queue',
        durationSeconds: durationSec,
        audioUrl: resolvedUrl,
        coverColor: const Color(0xFFD97706),
        isLocal: resolvedIsLocal,
        addedBy: 'Partner',
        thumbnailUrl: thumb,
      );
      _songs.insert(0, syncedSong);
      matchIdx = 0;
    }

    final bool switchedTrack = matchIdx != -1 && matchIdx != _currentSongIndex;
    if (switchedTrack) {
      _currentSongIndex = matchIdx;
      _songDuration = Duration(seconds: _songs[matchIdx].durationSeconds);
    }

    if (type == 'SELECT' || type == 'PLAY') {
      if (type == 'PLAY' && !switchedTrack && (_useExoForCurrent || _songPlayer.state == PlayerState.paused || _songPlayer.state == PlayerState.playing)) {
        if (positionSec != null && (_songPosition.inSeconds - positionSec).abs() > 2) {
          final target = Duration(seconds: positionSec);
          _songPosition = target;
          songPositionNotifier.value = target;
          if (_useExoForCurrent) {
            await _jaPlayer.seek(target);
          } else {
            await _songPlayer.seek(target);
          }
        }
        _exoUserPaused = false;
        _isSongPlaying = true;
        if (_useExoForCurrent) {
          unawaited(_jaPlayer.play());
        } else {
          await _songPlayer.resume();
        }
        _syncNotificationState();
      } else {
        final startPos = Duration(seconds: positionSec ?? 0);
        _songPosition = startPos;
        songPositionNotifier.value = startPos;
        _exoUserPaused = false;
        _isSongPlaying = true;
        await _playCurrentSongWithCrossfade();
        if (positionSec != null && positionSec > 2) {
          if (_useExoForCurrent) {
            await _jaPlayer.seek(startPos);
          } else {
            await _songPlayer.seek(startPos);
          }
        }
      }
    } else if (type == 'PAUSE') {
      _exoUserPaused = true;
      _isSongPlaying = false;
      _syncNotificationState();
      if (_useExoForCurrent) {
        await _jaPlayer.pause();
      } else {
        await _songPlayer.pause();
      }
      if (positionSec != null && (_songPosition.inSeconds - positionSec).abs() > 2) {
        final target = Duration(seconds: positionSec);
        _songPosition = target;
        songPositionNotifier.value = target;
        if (_useExoForCurrent) {
          await _jaPlayer.seek(target);
        } else {
          await _songPlayer.seek(target);
        }
      }
    } else if (type == 'SEEK' && positionSec != null) {
      final target = Duration(seconds: positionSec);
      _songPosition = target;
      songPositionNotifier.value = target;
      if (_useExoForCurrent) {
        await _jaPlayer.seek(target);
      } else {
        await _songPlayer.seek(target);
      }
    }
    notifyListeners();
  }

  void endListenTogether() {
    _isListenTogetherActive = false;
    _syncChannel?.unsubscribe();
    _syncChannel = null;
    notifyListeners();
  }

  void setListenController(String mode) {
    _listenController = mode;
    if (mode == 'me') {
      _remoteControlHostUid = _syncUserId;
    } else {
      _remoteControlHostUid = null;
    }
    _broadcastControlPayload({'type': 'CONTROL_MODE', 'mode': mode});
    notifyListeners();
  }

  void sendRoomReaction(String emoji) {
    _reactionSeq++;
    roomReactionNotifier.value = (emoji: emoji, seq: _reactionSeq);
    _broadcastControlPayload({'type': 'REACTION', 'emoji': emoji});
  }

  void _broadcastControlPayload(Map<String, dynamic> extra) {
    if (!_isListenTogetherActive && _syncChannel == null && _syncSpaceId.isEmpty) return;
    try {
      final payload = {
        ...extra,
        'senderId': _syncUserId,
        'eventId': '${_syncUserId}_${DateTime.now().microsecondsSinceEpoch}',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      if (_syncChannel != null) {
        _syncChannel!.sendBroadcastMessage(event: 'playback_update', payload: payload);
        _syncChannel!.sendBroadcastMessage(event: 'playback_sync', payload: payload);
      }
      if (_syncSpaceId.isNotEmpty) {
        SupabaseService.broadcastEvent(
          spaceId: _syncSpaceId,
          eventType: 'MUSIC_PLAYBACK',
          payload: payload,
        );
      }
    } catch (_) {}
  }

  void _broadcastSync(String type, int positionSec) {
    if (!_isListenTogetherActive && _syncChannel == null && _syncSpaceId.isEmpty) return;
    try {
      final payload = {
        'type': type,
        'senderId': _syncUserId,
        'eventId': '${_syncUserId}_${DateTime.now().microsecondsSinceEpoch}',
        'songIndex': _currentSongIndex,
        'positionSec': positionSec,
        'songId': currentSong.id,
        'youtubeId': currentSong.youtubeId,
        'title': currentSong.title,
        'artist': currentSong.artist,
        'durationSeconds': currentSong.durationSeconds,
        'thumbnailUrl': currentSong.thumbnailUrl,
        'isLocal': currentSong.isLocal,
        // Only send remote URL across network, never device sandbox paths like /data/user/0/...
        'audioUrl': currentSong.isLocal ? null : currentSong.audioUrl,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      if (_syncChannel != null) {
        _syncChannel!.sendBroadcastMessage(
          event: 'playback_update',
          payload: payload,
        );
        _syncChannel!.sendBroadcastMessage(
          event: 'playback_sync',
          payload: payload,
        );
      }

      if (_syncSpaceId.isNotEmpty) {
        SupabaseService.broadcastEvent(
          spaceId: _syncSpaceId,
          eventType: 'MUSIC_PLAYBACK',
          payload: payload,
        );
      }
    } catch (_) {}
  }

  // -------------------------------------------------------------
  // DUCKING FOR MEDIA & TOP BAR QUICK TOGGLE
  // -------------------------------------------------------------
  bool _wasSongMuted = false;
  bool _wasAtmosphereMuted = false;

  /// Top Bar Master Mute / Unmute Toggle:
  /// Instantly turns off/on any currently playing song or atmosphere soundscape with 0ms UI delay.
  Future<void> toggleMasterMute() async {
    final currentlyPlaying = isPlaying;

    if (currentlyPlaying) {
      // 1. INSTANT OPTIMISTIC UI FLIP (0ms reaction, zero delay):
      _wasSongMuted = _isSongPlaying;
      _wasAtmosphereMuted = _isAtmospherePlaying;
      _isSongPlaying = false;
      _isAtmospherePlaying = false;
      notifyListeners();

      // 2. Dispatch audio pause asynchronously in background:
      if (_wasSongMuted) {
        _syncNotificationState();
        _broadcastSync('PAUSE', _songPosition.inSeconds);
        _songPlayer.pause().catchError((e) {
          debugPrint('Error pausing song in mute: $e');
        });
      }
      if (_wasAtmosphereMuted) {
        pauseAtmosphere().catchError((e) {
          debugPrint('Error pausing atmosphere in mute: $e');
        });
      }
    } else {
      // 1. INSTANT OPTIMISTIC UI FLIP (0ms reaction, zero delay):
      final shouldResumeSong = _wasSongMuted || (_songs.isNotEmpty && !_wasAtmosphereMuted);
      final shouldResumeAtmo = _wasAtmosphereMuted || (!_wasSongMuted && _songs.isEmpty);

      if (shouldResumeSong) _isSongPlaying = true;
      if (shouldResumeAtmo) _isAtmospherePlaying = true;
      notifyListeners();

      // 2. Resume audio in background:
      try {
        if (shouldResumeSong) {
          await resumeSong();
        }
        if (shouldResumeAtmo) {
          await resumeAtmosphere();
        }
      } catch (e) {
        debugPrint('Error resuming audio in unmute: $e');
      } finally {
        _wasSongMuted = false;
        _wasAtmosphereMuted = false;
        _syncNotificationState();
        notifyListeners();
      }
    }
  }

  Future<void> toggleMusic() async {
    await toggleMasterMute();
  }

  void duckForMedia() {
    if (_isSongPlaying) {
      _wasSongPlayingBeforeDuck = true;
      _isSongPlaying = false;
      _songPlayer.pause().catchError((_) {});
    }
    if (_isAtmospherePlaying) {
      _wasAtmospherePlayingBeforeDuck = true;
      _isAtmospherePlaying = false;
      // Pause atmosphere stems asynchronously without blocking the UI thread
      Future.microtask(() => pauseAtmosphere());
    }
    notifyListeners();
  }

  void restoreFromMedia() {
    if (_wasSongPlayingBeforeDuck) {
      resumeSong();
      _wasSongPlayingBeforeDuck = false;
    }
    if (_wasAtmospherePlayingBeforeDuck) {
      resumeAtmosphere();
      _wasAtmospherePlayingBeforeDuck = false;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _musicCloudSub?.cancel();
    _playlistFirebaseSub?.cancel();
    audioHandler?.clearNotification();
    unawaited(_jaPlayer.dispose());
    _songPlayer.dispose();
    _crossfadePlayer?.dispose();
    for (final p in _stemPlayers.values) {
      p.dispose();
    }
    _syncChannel?.unsubscribe();
    songPositionNotifier.dispose();
    super.dispose();
  }
}
