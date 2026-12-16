import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../../core/services/lrc_lyrics_service.dart';
import '../../../core/utils/lyric_transliterator.dart';
import '../../../providers/audio_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../widgets/editorial_ui.dart';

enum _LyricScriptMode { both, english, original }

/// Inline scrollable Synced Lyrics card embedded directly on [NowPlayingScreen].
class InlineLyricsSection extends StatefulWidget {
  final String title;
  final String artist;
  final int durationSeconds;

  const InlineLyricsSection({
    super.key,
    required this.title,
    required this.artist,
    required this.durationSeconds,
  });

  @override
  State<InlineLyricsSection> createState() => _InlineLyricsSectionState();
}

class _InlineLyricsSectionState extends State<InlineLyricsSection> {
  List<LyricLine> _lyrics = [];
  bool _isLoading = true;
  bool _hasNonLatinScript = false;
  _LyricScriptMode _scriptMode = _LyricScriptMode.both;

  @override
  void initState() {
    super.initState();
    _loadLyrics();
  }

  @override
  void didUpdateWidget(covariant InlineLyricsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title || oldWidget.artist != widget.artist) {
      setState(() => _isLoading = true);
      _loadLyrics();
    }
  }

  int _lastAutoScrolledIdx = -1;
  bool _autoScroll = true;
  final Map<int, GlobalKey> _lineKeys = {};

  Future<void> _loadLyrics() async {
    final lines = await LrcLyricsService.instance.fetchLyrics(
      title: widget.title,
      artist: widget.artist,
      durationSeconds: widget.durationSeconds,
    );
    if (!mounted) return;
    final hasDevanagari = lines.any((l) => LyricTransliterator.hasDevanagari(l.text));
    setState(() {
      _lyrics = lines;
      _hasNonLatinScript = hasDevanagari;
      _isLoading = false;
      _lastAutoScrolledIdx = -1;
      _lineKeys.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final audio = context.watch<AudioProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    return EditorialCard(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 22),
      radius: 24,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lyrics_outlined, size: 17, color: palette.accentColor),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'Lyrics',
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryText,
                  ),
                ),
              ),
              if (_lyrics.isNotEmpty)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _autoScroll = !_autoScroll);
                  },
                  child: Container(
                    margin: const EdgeInsets.only(right: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _autoScroll
                          ? palette.accentColor.withValues(alpha: 0.16)
                          : palette.subtleFillColor(isDark),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: _autoScroll
                            ? palette.accentColor
                            : palette.crispBorderColor(isDark),
                      ),
                    ),
                    child: Text(
                      'Auto',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: _autoScroll ? palette.accentColor : palette.secondaryText,
                      ),
                    ),
                  ),
                ),
              if (_hasNonLatinScript)
                _ScriptModeToggle(
                  mode: _scriptMode,
                  onChanged: (m) => setState(() => _scriptMode = m),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_isLoading)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 28),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(strokeWidth: 2, color: palette.accentColor),
                    const SizedBox(height: 10),
                    Text(
                      'Fetching synchronized lyrics...',
                      style: TextStyle(color: palette.secondaryText, fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else if (_lyrics.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text(
                  'No lyrics found for this song 🍃\nEnjoy the melody.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: palette.secondaryText, fontSize: 13, height: 1.5),
                ),
              ),
            )
          else
            ValueListenableBuilder<Duration>(
              valueListenable: audio.songPositionNotifier,
              builder: (context, livePos, _) {
                int activeIdx = -1;
                for (int i = 0; i < _lyrics.length; i++) {
                  if (livePos >= _lyrics[i].timestamp) {
                    activeIdx = i;
                  } else {
                    break;
                  }
                }
                if (_autoScroll &&
                    activeIdx >= 0 &&
                    activeIdx != _lastAutoScrolledIdx) {
                  _lastAutoScrolledIdx = activeIdx;
                  final k = _lineKeys[activeIdx];
                  if (k != null) {
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      final ctx = k.currentContext;
                      if (ctx != null && mounted) {
                        Scrollable.ensureVisible(
                          ctx,
                          alignment: 0.42,
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                        );
                      }
                    });
                  }
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int idx = 0; idx < _lyrics.length; idx++)
                      _LyricLineTile(
                        key: _lineKeys.putIfAbsent(idx, () => GlobalKey()),
                        line: _lyrics[idx],
                        isActive: idx == activeIdx,
                        isPast: idx < activeIdx,
                        scriptMode: _scriptMode,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          audio.seekSong(_lyrics[idx].timestamp);
                        },
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

class _ScriptModeToggle extends StatelessWidget {
  final _LyricScriptMode mode;
  final ValueChanged<_LyricScriptMode> onChanged;

  const _ScriptModeToggle({
    required this.mode,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    final palette = themeProvider.currentPalette;
    final isDark = themeProvider.isDark;

    Widget chip(String label, _LyricScriptMode target) {
      final selected = mode == target;
      return GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          onChanged(target);
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? palette.accentColor : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: selected ? palette.onAccentText : palette.secondaryText,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.subtleFillColor(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.crispBorderColor(isDark)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip('Both', _LyricScriptMode.both),
          chip('English', _LyricScriptMode.english),
          chip('Original', _LyricScriptMode.original),
        ],
      ),
    );
  }
}

class _LyricLineTile extends StatelessWidget {
  final LyricLine line;
  final bool isActive;
  final bool isPast;
  final _LyricScriptMode scriptMode;
  final VoidCallback onTap;

  const _LyricLineTile({
    super.key,
    required this.line,
    required this.isActive,
    required this.isPast,
    required this.scriptMode,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final palette = context.watch<ThemeProvider>().currentPalette;
    final roman = LyricTransliterator.toRomanEnglish(line.text);

    final primaryText = switch (scriptMode) {
      _LyricScriptMode.both => roman ?? line.text,
      _LyricScriptMode.english => roman ?? line.text,
      _LyricScriptMode.original => line.text,
    };
    final secondaryText =
        (scriptMode == _LyricScriptMode.both && roman != null && roman != line.text)
            ? line.text
            : null;

    final mainColor = isActive
        ? palette.accentColor
        : (isPast
            ? palette.secondaryText.withValues(alpha: 0.52)
            : palette.primaryText.withValues(alpha: 0.85));

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 6),
        decoration: BoxDecoration(
          color: isActive ? palette.accentColor.withValues(alpha: 0.10) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              primaryText,
              style: TextStyle(
                fontSize: isActive ? 18 : 15,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: mainColor,
                height: 1.38,
              ),
            ),
            if (secondaryText != null) ...[
              const SizedBox(height: 2),
              Text(
                secondaryText,
                style: TextStyle(
                  fontSize: isActive ? 12.5 : 11.5,
                  color: palette.secondaryText.withValues(alpha: isActive ? 0.90 : 0.65),
                  height: 1.3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kept for any external callers needing a modal lyrics fallback.
class LyricsSheet extends StatelessWidget {
  final String title;
  final String artist;
  final int durationSeconds;

  const LyricsSheet({
    super.key,
    required this.title,
    required this.artist,
    required this.durationSeconds,
  });

  static Future<void> show(
    BuildContext context, {
    required String title,
    required String artist,
    required int durationSeconds,
  }) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        builder: (_, ctrl) => SingleChildScrollView(
          controller: ctrl,
          padding: const EdgeInsets.all(16),
          child: InlineLyricsSection(
            title: title,
            artist: artist,
            durationSeconds: durationSeconds,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return InlineLyricsSection(
      title: title,
      artist: artist,
      durationSeconds: durationSeconds,
    );
  }
}
