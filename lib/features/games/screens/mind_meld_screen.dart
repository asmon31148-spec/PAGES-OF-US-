import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:games_core/games_core.dart';
import 'package:provider/provider.dart';
import '../../../core/theme/models/theme_palette.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/memories_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';
import '../services/playroom_rtdb_service.dart';
import '../solo/solo_mode_sheet.dart';
import '../solo/solo_stats_service.dart';
import '../widgets/playroom_fx.dart';

class _MindMeldThemeEntry {
  final String word;
  final List<String> categories;
  const _MindMeldThemeEntry({required this.word, required this.categories});
}

class _WordPairTrail {
  final String myWord;
  final String partnerWord;
  final bool matched;
  const _WordPairTrail({
    required this.myWord,
    required this.partnerWord,
    required this.matched,
  });
}

class MindMeldScreen extends StatefulWidget {
  final String matchId;
  final String myUid;
  final String myName;
  final String partnerUid;
  final String partnerName;
  final bool startInTutorial;
  final SoloLaunchConfig? soloConfig;

  const MindMeldScreen({
    super.key,
    required this.matchId,
    required this.myUid,
    required this.myName,
    required this.partnerUid,
    required this.partnerName,
    this.startInTutorial = false,
    this.soloConfig,
  });

  @override
  State<MindMeldScreen> createState() => _MindMeldScreenState();
}

class _MindMeldScreenState extends State<MindMeldScreen> {
  final _rtdb = PlayroomRtdbService.instance;
  final _wordCtrl = TextEditingController();

  List<_MindMeldThemeEntry> _sessionThemes = const [];
  List<Set<String>> _extraAliases = const [];
  int _syncScore = 0;
  int _themeIdx = 0;
  int _attempt = 1;
  int _sessionPoints = 0;
  bool _usedClueThisTheme = false;
  String? _activeClue;
  bool _prevAttemptOne = false;

  final List<_WordPairTrail> _trail = [];
  final List<String> _keepsakes = [];

  bool _myLocked = false;
  bool _partnerLocked = false;
  bool _resolving = false;
  String? _lastMissPairA;
  String? _lastMissPairB;
  bool _countItProposed = false;
  bool _sessionFinished = false;
  bool _savedToLibrary = false;

  StreamSubscription? _metaSub;
  StreamSubscription? _locksSub;
  StreamSubscription? _statsSub;
  Timer? _waitTimer;
  int _waitSeconds = 0;
  int _seed = 1;
  String _playerA = '';
  String _playerB = '';

  bool _inTutorial = false;
  int _tutStep = 0;

  // Idempotency guard so repeated metadata/lock snapshots never double-score a theme
  final Set<int> _scoredThemes = {};

  // Solo mode state
  bool get _isSolo => widget.soloConfig != null;
  late SeededRng _soloRng;
  BotProfile? _botProfile;
  MindMeldConceptCluster? _soloTarget;
  String? _botReaction;
  String? _progressiveHint;
  final List<_MindMeldThemeEntry> _allThemesPool = [];

  @override
  void initState() {
    super.initState();
    unawaited(SoloStatsService.ensureLoaded());
    _loadThemesAndInit();
    _waitTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _inTutorial || _sessionFinished || _isSolo) return;
      if (_myLocked != _partnerLocked) {
        setState(() => _waitSeconds++);
      } else {
        _waitSeconds = 0;
      }
    });
  }

  Future<void> _loadThemesAndInit() async {
    final raw = await rootBundle.loadString('assets/games/mind_meld_themes.json');
    final decoded = jsonDecode(raw) as List;
    final pool = decoded
        .whereType<Map>()
        .map((m) => _MindMeldThemeEntry(
              word: m['word']?.toString() ?? 'Rain',
              categories: (m['categories'] as List?)
                      ?.map((e) => e.toString())
                      .toList() ??
                  const ['a feeling'],
            ))
        .toList();

    if (widget.startInTutorial || widget.matchId == 'tutorial') {
      _sessionThemes = [
        const _MindMeldThemeEntry(
          word: 'Rain',
          categories: ['a weather', 'a drink', 'a snack'],
        ),
      ];
      setState(() => _inTutorial = true);
      return;
    }

    _allThemesPool
      ..clear()
      ..addAll(pool);

    if (_isSolo) {
      _startSoloSession();
      return;
    }

    _statsSub = _rtdb.streamStats().listen((stats) {
      if (!mounted) return;
      final score = (stats['mindMeldSyncScore'] as num?)?.toInt() ?? 0;
      final aliases = <Set<String>>[];
      if (stats['mindMeldAliases'] is Map) {
        (stats['mindMeldAliases'] as Map).forEach((_, val) {
          if (val is List) {
            aliases.add(val.map((e) => e.toString()).toSet());
          }
        });
      }
      setState(() {
        _syncScore = score;
        _extraAliases = aliases;
      });
    });

    _metaSub = _rtdb.streamMatchMeta(widget.matchId).listen((meta) {
      if (!mounted || meta == null) return;
      _seed = (meta['seed'] as num?)?.toInt() ?? 1;
      _playerA = meta['playerA']?.toString() ?? widget.myUid;
      _playerB = meta['playerB']?.toString() ?? widget.partnerUid;
      if (_sessionThemes.isEmpty) {
        final shuffled = SeededRng(_seed).shuffled(pool);
        _sessionThemes = shuffled.take(MindMeldConstants.themesPerSession).toList();
      }
      if (meta['clue_$_themeIdx'] != null) {
        _activeClue = meta['clue_$_themeIdx']?.toString();
        _usedClueThisTheme = true;
      }
      if (meta['countItAccepted_$_themeIdx'] == true && !_sessionFinished) {
        _handleMatchSuccess(manualCountIt: true);
      }
      _bindLocks();
      setState(() {});
    });
  }

  void _bindLocks() {
    final key = 'mm_${_themeIdx}_$_attempt';
    _locksSub?.cancel();
    _locksSub = _rtdb.streamLocks(widget.matchId, key).listen((locks) async {
      if (!mounted || _resolving || _sessionFinished) return;
      final pA = _playerA.isNotEmpty ? _playerA : widget.myUid;
      final pB = _playerB.isNotEmpty ? _playerB : widget.partnerUid;
      _myLocked = locks[widget.myUid] == true;
      _partnerLocked = locks[widget.partnerUid] == true;

      if (locks[pA] == true && locks[pB] == true) {
        _resolving = true;
        final secMe = await _rtdb.readSecret(
          matchId: widget.matchId,
          uid: widget.myUid,
          turnKey: key,
        );
        final secPartner = await _rtdb.readSecret(
          matchId: widget.matchId,
          uid: widget.partnerUid,
          turnKey: key,
        );
        final myW = secMe?['word']?.toString() ?? '';
        final pW = secPartner?['word']?.toString() ?? '';
        if (myW.isNotEmpty && pW.isNotEmpty) {
          final matched = MindMeldMatcher.isMatch(
            myW,
            pW,
            extraAliasGroups: _extraAliases,
          );
          _trail.add(_WordPairTrail(myWord: myW, partnerWord: pW, matched: matched));
          _myLocked = false;
          _partnerLocked = false;
          _waitSeconds = 0;

          if (matched) {
            await _handleMatchSuccess();
          } else {
            _lastMissPairA = myW;
            _lastMissPairB = pW;
            _countItProposed = false;
            if (_attempt >= MindMeldConstants.maxAttemptsPerTheme) {
              _advanceTheme(matched: false);
            } else {
              _attempt++;
            }
          }
        }
        _resolving = false;
      }
      if (mounted) setState(() {});
    });
  }

  Future<void> _handleMatchSuccess({bool manualCountIt = false}) async {
    if (_scoredThemes.contains(_themeIdx)) return;
    _scoredThemes.add(_themeIdx);
    unawaited(PlayroomAudioFx.play(PlayroomChime.match));

    final pts = MindMeldMatcher.scoreTheme(
      attemptNumber: _attempt,
      usedClue: _usedClueThisTheme,
      previousWasAttemptOne: _prevAttemptOne,
    );
    _prevAttemptOne = _attempt == 1;
    _sessionPoints += pts;
    if (!_isSolo && widget.myUid == _playerA) {
      await _rtdb.addMindMeldSyncScore(pts);
    }
    if (!_isSolo && manualCountIt && _lastMissPairA != null && _lastMissPairB != null) {
      await _rtdb.addMindMeldAliasGroup([_lastMissPairA!, _lastMissPairB!]);
    }
    _advanceTheme(matched: true);
  }

  void _startSoloSession({int? customSeed}) {
    final cfg = widget.soloConfig!;
    _botProfile = BotProfile.forGame(
      gameId: 'mind_meld',
      difficulty: cfg.difficulty,
      personality: cfg.personality,
    );
    _seed = customSeed ?? DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF;
    _soloRng = SeededRng(_seed);
    _sessionThemes = _soloRng.shuffled(_allThemesPool).take(MindMeldConstants.themesPerSession).toList();
    _scoredThemes.clear();
    _trail.clear();
    _keepsakes.clear();
    _themeIdx = 0;
    _attempt = 1;
    _sessionPoints = 0;
    _usedClueThisTheme = false;
    _activeClue = null;
    _prevAttemptOne = false;
    _sessionFinished = false;
    _savedToLibrary = false;
    _botReaction = null;
    _progressiveHint = null;
    _pickSoloTargetForCurrentTheme();
    if (mounted) setState(() {});
  }

  void _pickSoloTargetForCurrentTheme() {
    if (!_isSolo || _sessionThemes.isEmpty) return;
    final t = _sessionThemes[_themeIdx];
    _soloTarget = MindMeldBot.pickTargetForTheme(
      themeWord: t.word,
      categories: t.categories,
      difficulty: widget.soloConfig!.difficulty,
      rng: _soloRng,
    );
    _botReaction = null;
    _progressiveHint = null;
  }

  void _advanceTheme({required bool matched}) {
    final themeWord = _sessionThemes[_themeIdx].word;
    final wordsList = _trail.expand((t) => [t.myWord, t.partnerWord]).toList();
    if (wordsList.isNotEmpty) {
      _keepsakes.add(
        'On $themeWord: ${wordsList.join(", ")}${matched ? " ✨" : " (so close)"}',
      );
    }

    _trail.clear();
    _attempt = 1;
    _usedClueThisTheme = false;
    _activeClue = null;
    _lastMissPairA = null;
    _lastMissPairB = null;
    _countItProposed = false;
    _botReaction = null;
    _progressiveHint = null;

    if (_themeIdx + 1 >= _sessionThemes.length) {
      _sessionFinished = true;
      if (_isSolo) {
        unawaited(SoloStatsService.recordMatch(
          gameId: 'mind_meld',
          difficulty: widget.soloConfig!.difficulty,
          won: _sessionPoints > 0 ? true : null,
          score: _sessionPoints,
        ));
      } else {
        unawaited(_rtdb.cancelLobby('mind_meld'));
      }
    } else {
      _themeIdx++;
      if (_isSolo) {
        _pickSoloTargetForCurrentTheme();
      } else {
        _bindLocks();
      }
    }
  }

  Future<void> _lockWord() async {
    final word = _wordCtrl.text.trim();
    if (word.isEmpty) return;

    if (_inTutorial) {
      HapticFeedback.lightImpact();
      final norm = MindMeldMatcher.normalize(word);
      if (_tutStep == 0) {
        _trail.add(_WordPairTrail(myWord: word, partnerWord: 'umbrella', matched: false));
        _tutStep = 1;
        _wordCtrl.clear();
        setState(() {});
      } else {
        _trail.add(_WordPairTrail(myWord: word, partnerWord: word, matched: true));
        _rtdb.markTutorialCompleted(widget.myUid, 'mind_meld');
        _wordCtrl.clear();
        setState(() {
          _tutStep = 2;
          _inTutorial = false;
        });
        if (widget.matchId == 'tutorial' && norm.isNotEmpty) {
          Future.delayed(const Duration(milliseconds: 600), () {
            if (mounted) Navigator.pop(context);
          });
        }
      }
      return;
    }

    // Prevent reusing any word already on the trail
    final norm = MindMeldMatcher.normalize(word);
    final used = _trail
        .expand((t) => [MindMeldMatcher.normalize(t.myWord), MindMeldMatcher.normalize(t.partnerWord)])
        .toSet();
    if (used.contains(norm)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('That word is already on the trail — try a new bridge!')),
      );
      return;
    }

    HapticFeedback.mediumImpact();
    SoloStatsService.playSfx();
    _wordCtrl.clear();

    if (_isSolo) {
      _resolveSoloWord(word);
      return;
    }

    setState(() => _myLocked = true);
    await _rtdb.submitSecretAndLock(
      matchId: widget.matchId,
      turnKey: 'mm_${_themeIdx}_$_attempt',
      uid: widget.myUid,
      secretPayload: {'word': word},
    );
  }

  @override
  void dispose() {
    _waitTimer?.cancel();
    _metaSub?.cancel();
    _locksSub?.cancel();
    _statsSub?.cancel();
    _wordCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.watch<ThemeProvider>();
    final palette = theme.currentPalette;
    final isDark = theme.isDark;
    final level = MindMeldLevels.currentForScore(_syncScore);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: _sessionThemes.isEmpty
              ? Center(child: CircularProgressIndicator(color: palette.accentColor))
              : Column(
                  children: [
                    // App bar with Sync score & level
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(Icons.arrow_back_ios_new_rounded, color: palette.primaryText, size: 18),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isSolo
                                      ? 'Mind Meld · Solo ($_sessionPoints pts)'
                                      : 'Mind Meld · Sync $_syncScore',
                                  style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: palette.primaryText,
                                  ),
                                ),
                                Text(
                                  _isSolo
                                      ? '${_botProfile?.name ?? "Bot"}${widget.soloConfig!.isPracticeMode ? " · Practice" : ""}'
                                      : level.name,
                                  style: TextStyle(fontSize: 11, color: palette.secondaryText),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.help_outline_rounded, color: palette.primaryText, size: 20),
                            onPressed: () => PlayroomRulesSheet.show(
                              context,
                              gameId: 'mind_meld',
                              onStartTutorial: () => setState(() {
                                _inTutorial = true;
                                _tutStep = 0;
                                _trail.clear();
                              }),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (_sessionFinished)
                      Expanded(child: _buildResultView(palette, isDark))
                    else ...[
                      // Compact 5-theme progress rail
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
                        child: Row(
                          children: List.generate(_sessionThemes.length, (i) {
                            final done = i < _themeIdx;
                            final active = i == _themeIdx;
                            return Expanded(
                              child: Container(
                                height: 4,
                                margin: EdgeInsets.only(right: i == _sessionThemes.length - 1 ? 0 : 6),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(2),
                                  color: done
                                      ? palette.accentColor
                                      : active
                                          ? palette.accentColor.withValues(alpha: 0.55)
                                          : palette.crispBorderColor(isDark),
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      // Stitched theme label
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
                        child: EditorialCard(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          radius: 18,
                          child: Column(
                            children: [
                              Text(
                                _isSolo && widget.soloConfig!.isPracticeMode
                                    ? 'THEME ${_themeIdx + 1}/${_sessionThemes.length} · PRACTICE ($_attempt)'
                                    : 'THEME ${_themeIdx + 1}/${_sessionThemes.length} · ATTEMPT $_attempt/5',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                  color: palette.secondaryText,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _sessionThemes[_themeIdx].word,
                                style: TextStyle(
                                  fontFamily: 'serif',
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  color: palette.primaryText,
                                ),
                              ),
                              if (_activeClue != null) ...[
                                const SizedBox(height: 4),
                                Text(
                                  'Clue: Think of $_activeClue',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontStyle: FontStyle.italic,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ],
                              if (_botReaction != null) ...[
                                const SizedBox(height: 6),
                                Text(
                                  _botReaction!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: palette.secondaryText,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                              if (_progressiveHint != null) ...[
                                const SizedBox(height: 3),
                                Text(
                                  'Hint: $_progressiveHint',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: palette.accentColor,
                                  ),
                                ),
                              ],
                              if (_inTutorial) ...[
                                const SizedBox(height: 4),
                                Text(
                                  _tutStep == 0
                                      ? 'Tutorial: Type any word that reminds you of Rain (e.g. chai)!'
                                      : 'Now type a word that bridges "${_trail.first.myWord}" and "umbrella" (or tap Clue)!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 11.5, color: palette.accentColor),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // Word trail
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                          itemCount: _trail.length,
                          itemBuilder: (_, idx) {
                            final pair = _trail[idx];
                            return TweenAnimationBuilder<double>(
                              key: ValueKey('pair_${_themeIdx}_$idx'),
                              tween: Tween(begin: 0.92, end: 1.0),
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutBack,
                              builder: (_, scale, child) => Transform.scale(
                                scale: scale,
                                child: child,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(vertical: 5),
                                child: EditorialCard(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                radius: 14,
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        pair.myWord,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: palette.primaryText,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Builder(
                                        builder: (_) {
                                          final isClose = !pair.matched &&
                                              MindMeldMatcher.isCloseMatch(pair.myWord, pair.partnerWord);
                                          final lineColor = pair.matched
                                              ? palette.accentColor
                                              : isClose
                                                  ? const Color(0xFFF59E0B)
                                                  : palette.crispBorderColor(isDark);
                                          return Row(
                                            mainAxisAlignment: MainAxisAlignment.center,
                                            children: [
                                              Expanded(
                                                child: Container(height: 1.5, color: lineColor),
                                              ),
                                              Padding(
                                                padding: const EdgeInsets.symmetric(horizontal: 6),
                                                child: Icon(
                                                  pair.matched
                                                      ? Icons.favorite_rounded
                                                      : isClose
                                                          ? Icons.auto_awesome_rounded
                                                          : Icons.link_off_rounded,
                                                  size: 16,
                                                  color: pair.matched
                                                      ? palette.accentColor
                                                      : isClose
                                                          ? const Color(0xFFF59E0B)
                                                          : palette.secondaryText,
                                                ),
                                              ),
                                              Expanded(
                                                child: Container(height: 1.5, color: lineColor),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        pair.partnerWord,
                                        textAlign: TextAlign.end,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: palette.primaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            );
                          },
                        ),
                      ),

                      if (_lastMissPairA != null && !_inTutorial)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              TextButton.icon(
                                onPressed: _countItProposed
                                    ? null
                                    : () async {
                                        setState(() => _countItProposed = true);
                                        await _rtdb.updateMatchMeta(widget.matchId, {
                                          'countItProposed_$_themeIdx': widget.myUid,
                                        });
                                      },
                                icon: Icon(Icons.favorite_border, size: 16, color: palette.accentColor),
                                label: Text(
                                  _countItProposed ? 'Count it proposed...' : 'Count it?',
                                  style: TextStyle(color: palette.accentColor, fontSize: 12),
                                ),
                              ),
                              if (_waitSeconds >= MindMeldConstants.skipDelaySeconds)
                                TextButton(
                                  onPressed: () {
                                    setState(() => _advanceTheme(matched: false));
                                  },
                                  child: Text('Skip theme', style: TextStyle(color: palette.secondaryText)),
                                ),
                            ],
                          ),
                        ),

                      // Bottom Input Bar
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                        child: Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _wordCtrl,
                                enabled: !_myLocked,
                                style: TextStyle(color: palette.primaryText),
                                decoration: InputDecoration(
                                  hintText: _myLocked
                                      ? 'Locked! Waiting for ${widget.partnerName}...'
                                      : 'Type your word...',
                                  hintStyle: TextStyle(color: palette.secondaryText),
                                  filled: true,
                                  fillColor: palette.cardBackground,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    borderSide: BorderSide(color: palette.crispBorderColor(isDark)),
                                  ),
                                ),
                                onSubmitted: (_) => _lockWord(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: palette.primaryText,
                                side: BorderSide(color: palette.crispBorderColor(isDark)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                              ),
                              onPressed: _usedClueThisTheme
                                  ? null
                                  : () async {
                                      final clue = _sessionThemes[_themeIdx].categories.first;
                                      setState(() {
                                        _usedClueThisTheme = true;
                                        _activeClue = clue;
                                      });
                                      if (!_inTutorial && !_isSolo) {
                                        await _rtdb.updateMatchMeta(widget.matchId, {
                                          'clue_$_themeIdx': clue,
                                        });
                                      }
                                    },
                              child: const Text('Clue\n-2', textAlign: TextAlign.center, style: TextStyle(fontSize: 10.5)),
                            ),
                            const SizedBox(width: 6),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: palette.accentColor,
                                foregroundColor: palette.onAccentText,
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              ),
                              onPressed: _myLocked ? null : _lockWord,
                              child: const Text('Lock', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildResultView(ThemePalette palette, bool isDark) {
    final level = MindMeldLevels.currentForScore(_syncScore);
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        EditorialCard(
          padding: const EdgeInsets.all(18),
          radius: 20,
          child: Column(
            children: [
              Text(
                'Session Complete! +$_sessionPoints Sync',
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: palette.primaryText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Level: ${level.name}',
                style: TextStyle(fontSize: 13, color: palette.accentColor, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              for (final k in _keepsakes)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(
                    k,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5, color: palette.primaryText),
                  ),
                ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _savedToLibrary
                        ? null
                        : () async {
                            final spaceId = context.read<AuthProvider>().space?.id ?? '';
                            if (spaceId.isEmpty) return;
                            await context.read<MemoriesProvider>().addMilestone(
                                  spaceId: spaceId,
                                  title: 'Mind Meld Keepsake (+$_sessionPoints Sync)',
                                  date: DateTime.now().toIso8601String().split('T').first,
                                  story: _keepsakes.join('\n'),
                                  author: widget.myUid,
                                  authorNickname: widget.myName,
                                );
                            if (mounted) {
                              setState(() => _savedToLibrary = true);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Saved to Library → Journey ✨')),
                              );
                            }
                          },
                    icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                    label: Text(_savedToLibrary ? 'Saved to Journey ✓' : 'Save to Library'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.accentColor,
                      foregroundColor: palette.onAccentText,
                    ),
                    onPressed: _isSolo ? _startSoloSession : () => Navigator.pop(context),
                    child: Text(_isSolo ? 'Rematch' : 'Back to Playroom'),
                  ),
                  if (_isSolo)
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Playroom'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () async {
                        final spaceId = context.read<AuthProvider>().space?.id ?? '';
                        try {
                          await _rtdb.openLobby(
                            gameId: 'mind_meld',
                            hostUid: widget.myUid,
                            hostName: widget.myName,
                            spaceId: spaceId,
                          );
                        } catch (_) {}
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Sent Mind Meld rematch invite to ${widget.partnerName}!')),
                          );
                        }
                      },
                      child: const Text('Challenge Again'),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _resolveSoloWord(String word) {
    final target = _soloTarget;
    if (target == null) return;
    final cfg = widget.soloConfig!;
    final matched = MindMeldBot.matchesConcept(
      word,
      target,
      extraAliases: _extraAliases,
    );

    if (matched) {
      HapticFeedback.heavyImpact();
      unawaited(PlayroomAudioFx.play(PlayroomChime.match));
      _trail.add(_WordPairTrail(
        myWord: word,
        partnerWord: target.targetWord,
        matched: true,
      ));
      if (!cfg.isPracticeMode) {
        final pts = MindMeldMatcher.scoreTheme(
          attemptNumber: _attempt,
          usedClue: _usedClueThisTheme,
          previousWasAttemptOne: _prevAttemptOne,
        );
        _prevAttemptOne = _attempt == 1;
        _sessionPoints += pts;
      }
      _keepsakes.add(
        'On ${_sessionThemes[_themeIdx].word} (${target.category}): $word ↔ ${target.targetWord} ✨',
      );
      _advanceTheme(matched: true);
      setState(() {});
      return;
    }

    final reply = MindMeldBot.reactToMiss(
      target: target,
      attemptNumber: _attempt,
      difficulty: cfg.difficulty,
      personality: cfg.personality,
    );
    _trail.add(_WordPairTrail(
      myWord: word,
      partnerWord: '(${target.category})',
      matched: false,
    ));
    _botReaction = reply.reaction;
    _progressiveHint = reply.progressiveHint;

    if (!cfg.isPracticeMode && _attempt >= MindMeldConstants.maxAttemptsPerTheme) {
      _keepsakes.add(
        'On ${_sessionThemes[_themeIdx].word}: bot had "${target.targetWord}" (${target.category})',
      );
      _advanceTheme(matched: false);
    } else {
      _attempt++;
    }
    setState(() {});
  }
}
