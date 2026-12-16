import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/editorial_ui.dart';
import 'liquid_glass/shared_living_theme_background.dart';

class FullScreenVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final List<String>? videoParts;
  final String title;
  final String? subtitle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const FullScreenVideoPlayer({
    super.key,
    required this.videoUrl,
    this.videoParts,
    required this.title,
    this.subtitle,
    this.onEdit,
    this.onDelete,
  });

  @override
  State<FullScreenVideoPlayer> createState() => _FullScreenVideoPlayerState();
}

class _FullScreenVideoPlayerState extends State<FullScreenVideoPlayer> {
  late final List<String> _parts;
  final List<Duration?> _partDurations = [];
  int _currentPartIndex = 0;

  VideoPlayerController? _controller;
  VideoPlayerController? _nextController;
  int? _preloadingPartIndex;
  bool _isSwitchingPart = false;

  bool _isInitialized = false;
  bool _hasError = false;
  String _errorMessage = '';

  bool _showControls = true;
  bool _isLandscape = false;
  Timer? _controlsTimer;
  Timer? _positionTicker;

  // True Scrubber state
  bool _isDragging = false;
  double _dragPositionMs = 0.0;

  // Double tap feedback
  bool _showDoubleTapLeft = false;
  bool _showDoubleTapRight = false;
  Timer? _doubleTapFeedbackTimer;

  @override
  void initState() {
    super.initState();
    final provided = widget.videoParts?.where((u) => u.trim().isNotEmpty).toList() ?? [];
    _parts = provided.isNotEmpty ? provided : [widget.videoUrl.trim()];
    _partDurations.addAll(List<Duration?>.filled(_parts.length, null));
    _initVideoController();
  }

  VideoPlayerController _createControllerFor(String rawUrl) {
    final url = rawUrl.trim();
    if (url.startsWith('http://') || url.startsWith('https://')) {
      return VideoPlayerController.networkUrl(Uri.parse(url));
    } else if (url.startsWith('assets/')) {
      return VideoPlayerController.asset(url);
    } else {
      final filePath = url.replaceFirst('file://', '');
      return VideoPlayerController.file(File(filePath));
    }
  }

  Future<void> _initVideoController({int partIndex = 0, Duration? seekTo}) async {
    try {
      final ctrl = _createControllerFor(_parts[partIndex]);
      await ctrl.initialize();
      if (!mounted) {
        await ctrl.dispose();
        return;
      }

      final prev = _controller;
      if (prev != null) {
        prev.removeListener(_videoListener);
        unawaited(prev.dispose());
      }

      _controller = ctrl;
      _currentPartIndex = partIndex;
      _partDurations[partIndex] = ctrl.value.duration;

      if (seekTo != null && seekTo > Duration.zero) {
        await ctrl.seekTo(seekTo);
      }

      setState(() {
        _isInitialized = true;
        _hasError = false;
      });

      await ctrl.play();
      _startControlsTimer();
      _startPositionTicker();
      ctrl.addListener(_videoListener);
      _preloadNextPartIfNeeded();
    } catch (e) {
      if (mounted) {
        setState(() {
          _hasError = true;
          _errorMessage = 'Unable to play video: $e';
        });
      }
    }
  }

  Future<void> _preloadNextPartIfNeeded() async {
    final nextIdx = _currentPartIndex + 1;
    if (nextIdx >= _parts.length) return;
    if (_preloadingPartIndex == nextIdx && _nextController != null) return;

    final oldNext = _nextController;
    _nextController = null;
    _preloadingPartIndex = nextIdx;
    if (oldNext != null) {
      unawaited(oldNext.dispose());
    }

    try {
      final nextCtrl = _createControllerFor(_parts[nextIdx]);
      await nextCtrl.initialize();
      if (!mounted || _preloadingPartIndex != nextIdx) {
        await nextCtrl.dispose();
        return;
      }
      _nextController = nextCtrl;
      _partDurations[nextIdx] = nextCtrl.value.duration;
      if (mounted) setState(() {});
    } catch (_) {
      _preloadingPartIndex = null;
    }
  }

  Future<void> _advanceToNextPart() async {
    if (_isSwitchingPart) return;
    final nextIdx = _currentPartIndex + 1;
    if (nextIdx >= _parts.length) return;
    _isSwitchingPart = true;

    try {
      if (_nextController != null && _preloadingPartIndex == nextIdx && _nextController!.value.isInitialized) {
        final readyCtrl = _nextController!;
        _nextController = null;
        _preloadingPartIndex = null;

        final oldCtrl = _controller;
        oldCtrl?.removeListener(_videoListener);

        _controller = readyCtrl;
        _currentPartIndex = nextIdx;
        _partDurations[nextIdx] = readyCtrl.value.duration;
        readyCtrl.addListener(_videoListener);
        await readyCtrl.play();
        if (mounted) setState(() {});

        if (oldCtrl != null) {
          unawaited(oldCtrl.dispose());
        }
        _preloadNextPartIfNeeded();
      } else {
        await _initVideoController(partIndex: nextIdx);
      }
    } finally {
      _isSwitchingPart = false;
    }
  }

  void _videoListener() {
    if (!mounted) return;
    final ctrl = _controller;
    if (ctrl != null && ctrl.value.isInitialized && !_isSwitchingPart && !_isDragging) {
      final dur = ctrl.value.duration;
      final pos = ctrl.value.position;
      if (dur > Duration.zero &&
          _currentPartIndex + 1 < _parts.length &&
          (pos >= dur - const Duration(milliseconds: 140) ||
              (!ctrl.value.isPlaying && pos >= dur - const Duration(milliseconds: 300)))) {
        _advanceToNextPart();
        return;
      }
    }
    if (!_isDragging) {
      setState(() {});
    }
  }

  void _startPositionTicker() {
    _positionTicker?.cancel();
    _positionTicker = Timer.periodic(const Duration(milliseconds: 200), (_) {
      final ctrl = _controller;
      if (mounted && _isInitialized && ctrl != null && ctrl.value.isPlaying && !_isDragging) {
        setState(() {});
      }
    });
  }

  void _startControlsTimer() {
    _controlsTimer?.cancel();
    final ctrl = _controller;
    if (ctrl != null && ctrl.value.isPlaying && !_isDragging) {
      _controlsTimer = Timer(const Duration(milliseconds: 3500), () {
        final c = _controller;
        if (mounted && c != null && c.value.isPlaying && !_isDragging) {
          setState(() => _showControls = false);
        }
      });
    }
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) {
      _startControlsTimer();
    }
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null) return;
    setState(() {
      if (ctrl.value.isPlaying) {
        ctrl.pause();
        _showControls = true;
        _controlsTimer?.cancel();
      } else {
        ctrl.play();
        _startControlsTimer();
      }
    });
  }

  void _toggleOrientation() {
    setState(() => _isLandscape = !_isLandscape);

    if (_isLandscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
      ]);
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  Duration _estimatedPartDuration(int index) {
    final known = _partDurations[index];
    if (known != null && known > Duration.zero) return known;
    return _controller?.value.duration ?? Duration.zero;
  }

  Duration get _totalDuration {
    if (_parts.length <= 1) return _controller?.value.duration ?? Duration.zero;
    var sum = Duration.zero;
    for (int i = 0; i < _parts.length; i++) {
      sum += _estimatedPartDuration(i);
    }
    return sum;
  }

  Duration get _globalPosition {
    final pos = _controller?.value.position ?? Duration.zero;
    if (_parts.length <= 1) return pos;
    var offset = Duration.zero;
    for (int i = 0; i < _currentPartIndex; i++) {
      offset += _estimatedPartDuration(i);
    }
    return offset + pos;
  }

  Future<void> _seekGlobal(Duration globalTarget) async {
    final clamped = globalTarget < Duration.zero
        ? Duration.zero
        : (globalTarget > _totalDuration ? _totalDuration : globalTarget);
    if (_parts.length <= 1) {
      await _controller?.seekTo(clamped);
      return;
    }

    var acc = Duration.zero;
    for (int i = 0; i < _parts.length; i++) {
      final partDur = _estimatedPartDuration(i);
      if (clamped <= acc + partDur || i == _parts.length - 1) {
        final localOffset = (clamped - acc) < Duration.zero ? Duration.zero : (clamped - acc);
        if (i == _currentPartIndex) {
          await _controller?.seekTo(localOffset);
        } else {
          await _initVideoController(partIndex: i, seekTo: localOffset);
        }
        return;
      }
      acc += partDur;
    }
  }

  void _seekRelative(int seconds) {
    if (!_isInitialized || _controller == null) return;

    final target = _globalPosition + Duration(seconds: seconds);
    unawaited(_seekGlobal(target));
    _startControlsTimer();

    // Trigger visual feedback animation
    setState(() {
      if (seconds < 0) {
        _showDoubleTapLeft = true;
        _showDoubleTapRight = false;
      } else {
        _showDoubleTapRight = true;
        _showDoubleTapLeft = false;
      }
    });

    _doubleTapFeedbackTimer?.cancel();
    _doubleTapFeedbackTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) {
        setState(() {
          _showDoubleTapLeft = false;
          _showDoubleTapRight = false;
        });
      }
    });
  }

  String _formatDuration(Duration duration) {
    if (duration < Duration.zero) duration = Duration.zero;
    final hours = duration.inHours;
    final minutes = duration.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');

    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  void dispose() {
    _controlsTimer?.cancel();
    _positionTicker?.cancel();
    _doubleTapFeedbackTimer?.cancel();
    final c = _controller;
    if (c != null) {
      c.removeListener(_videoListener);
      c.dispose();
    }
    _nextController?.dispose();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Duration duration = Duration.zero;
    Duration position = Duration.zero;

    if (_isInitialized && _controller != null) {
      duration = _totalDuration;
      position = _isDragging
          ? Duration(milliseconds: _dragPositionMs.toInt())
          : _globalPosition;
    }

    final durationMs = duration.inMilliseconds > 0 ? duration.inMilliseconds.toDouble() : 0.0;
    final positionMs = position.inMilliseconds.toDouble().clamp(0.0, durationMs > 0 ? durationMs : 1.0);
    final caption = (widget.subtitle ?? '').trim();

    final videoStage = GestureDetector(
      onTap: _toggleControls,
      behavior: HitTestBehavior.opaque,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            color: const Color(0xFF0E1016),
          ),
          // Hidden pre-buffered next-part decoder for zero-delay part transitions
          if (_nextController != null && _nextController!.value.isInitialized)
            IgnorePointer(
              child: Opacity(
                opacity: 0.0,
                child: Center(
                  child: AspectRatio(
                    aspectRatio: _nextController!.value.aspectRatio > 0
                        ? _nextController!.value.aspectRatio
                        : 16 / 9,
                    child: VideoPlayer(_nextController!),
                  ),
                ),
              ),
            ),
          Center(
            child: _isInitialized && _controller != null
                ? AspectRatio(
                    aspectRatio: _controller!.value.aspectRatio > 0
                        ? _controller!.value.aspectRatio
                        : 16 / 9,
                    child: VideoPlayer(_controller!),
                  )
                : _hasError
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.error_outline_rounded, color: Color(0xFFE57373), size: 48),
                            const SizedBox(height: 12),
                            Text(
                              _errorMessage,
                              style: const TextStyle(color: Colors.white70, fontSize: 13),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      )
                    : const Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(color: Color(0xFFD4AF37), strokeWidth: 2.5),
                          SizedBox(height: 16),
                          Text(
                            'Loading cinema...',
                            style: TextStyle(color: Colors.white70, fontSize: 13),
                          ),
                        ],
                      ),
          ),
          // Double-tap gesture areas
          Positioned.fill(
            child: Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onDoubleTap: () => _seekRelative(-10),
                  ),
                ),
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onDoubleTap: () => _seekRelative(10),
                  ),
                ),
              ],
            ),
          ),
          if (_showDoubleTapLeft)
            Align(
              alignment: Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.only(left: 36),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.fast_rewind_rounded, color: Colors.white, size: 28),
                    SizedBox(width: 6),
                    Text('-10s', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
              ),
            ),
          if (_showDoubleTapRight)
            Align(
              alignment: Alignment.centerRight,
              child: Container(
                margin: const EdgeInsets.only(right: 36),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.black54,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('+10s', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                    SizedBox(width: 6),
                    Icon(Icons.fast_forward_rounded, color: Colors.white, size: 28),
                  ],
                ),
              ),
            ),
          // Controls Overlay
          AnimatedOpacity(
            opacity: _showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 200),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: Container(
                color: Colors.black.withValues(alpha: 0.44),
                child: Column(
                  mainAxisAlignment: _isLandscape
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.end,
                  children: [
                    if (_isLandscape) _buildTopBar(),
                    if (_isInitialized)
                      Expanded(
                        child: Center(child: _buildCenterControls()),
                      ),
                    if (_isInitialized)
                      _buildTruePlayBar(position, duration, positionMs, durationMs),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    if (_isLandscape) {
      return Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(child: videoStage),
      );
    }

    final theme = context.watch<ThemeProvider>();
    final isDark = theme.isDark;
    final palette = theme.currentPalette;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SharedLivingThemeBackground(
        child: SafeArea(
          child: Column(
            children: [
              // Theme-consistent top header bar
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () => Navigator.pop(context),
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: palette.flatSurfaceColor(isDark),
                          border: Border.all(color: palette.crispBorderColor(isDark)),
                        ),
                        child: Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 18,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        widget.title.isNotEmpty ? widget.title : 'Video Moment',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.fullscreen_rounded, color: palette.primaryText),
                      onPressed: _toggleOrientation,
                    ),
                  ],
                ),
              ),

              // Framed video stage
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: videoStage,
                  ),
                ),
              ),

              // Scrollable caption card below video (never overlaps video)
              if (caption.isNotEmpty && caption != 'Preserved Moment')
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  child: EditorialCard(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    radius: 18,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 130),
                      child: SingleChildScrollView(
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            caption,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.45,
                              color: palette.primaryText,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else
                const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (widget.subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle!,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              _isLandscape ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
              color: Colors.white,
              size: 26,
            ),
            onPressed: _toggleOrientation,
          ),
        ],
      ),
    );
  }

  Widget _buildCenterControls() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Rewind 10s button
        IconButton(
          iconSize: 34,
          icon: const Icon(Icons.replay_10_rounded, color: Colors.white),
          onPressed: () => _seekRelative(-10),
        ),
        const SizedBox(width: 28),

        // Play / Pause glowing circle
        GestureDetector(
          onTap: _togglePlayPause,
          child: Container(
            width: 66,
            height: 66,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFD4AF37),
              border: Border.all(color: Colors.white.withValues(alpha: 0.25), width: 1.0),
            ),
            child: Icon(
              (_controller?.value.isPlaying ?? false) ? Icons.pause_rounded : Icons.play_arrow_rounded,
              color: Colors.black,
              size: 38,
            ),
          ),
        ),
        const SizedBox(width: 28),

        // Forward 10s button
        IconButton(
          iconSize: 34,
          icon: const Icon(Icons.forward_10_rounded, color: Colors.white),
          onPressed: () => _seekRelative(10),
        ),
      ],
    );
  }

  Widget _buildTruePlayBar(Duration position, Duration duration, double positionMs, double durationMs) {
    // Calculate buffered range
    double bufferedFraction = 0.0;
    final ctrl = _controller;
    if (durationMs > 0 && ctrl != null && ctrl.value.buffered.isNotEmpty) {
      var offsetMs = 0;
      for (int i = 0; i < _currentPartIndex; i++) {
        offsetMs += _estimatedPartDuration(i).inMilliseconds;
      }
      final lastBuffered = ctrl.value.buffered.last.end.inMilliseconds + offsetMs;
      bufferedFraction = (lastBuffered / durationMs).clamp(0.0, 1.0);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Interactive Custom Slider Track
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              activeTrackColor: const Color(0xFFD4AF37),
              inactiveTrackColor: Colors.white24,
              secondaryActiveTrackColor: Colors.white54,
              thumbColor: const Color(0xFFD4AF37),
              overlayColor: const Color(0xFFD4AF37).withValues(alpha: 0.2),
              thumbShape: RoundSliderThumbShape(
                enabledThumbRadius: _isDragging ? 8 : 6,
                elevation: 4,
              ),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
            ),
            child: Slider(
              value: durationMs > 0 ? positionMs : 0.0,
              min: 0.0,
              max: durationMs > 0 ? durationMs : 1.0,
              secondaryTrackValue: durationMs > 0 ? bufferedFraction * durationMs : null,
              onChangeStart: (val) {
                _controlsTimer?.cancel();
                setState(() {
                  _isDragging = true;
                  _dragPositionMs = val;
                });
              },
              onChanged: (val) {
                setState(() {
                  _dragPositionMs = val;
                });
              },
              onChangeEnd: (val) async {
                final target = Duration(milliseconds: val.toInt());
                await _seekGlobal(target);
                setState(() {
                  _isDragging = false;
                });
                _startControlsTimer();
              },
            ),
          ),

          // Timestamps row (Real current position and real duration)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _formatDuration(position),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                Text(
                  durationMs > 0 ? _formatDuration(duration) : '--:--',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.65),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
