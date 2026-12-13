import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import '../../../core/widgets/liquid_glass/shared_living_theme_background.dart';
import '../../../main.dart';
import '../../../providers/theme_provider.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  VideoPlayerController? _ctrl;
  bool _videoReady = false;
  bool _navigated = false;
  Timer? _fallbackTimer;

  @override
  void initState() {
    super.initState();
    _initSplashVideo();
  }

  Future<void> _initSplashVideo() async {
    // Hard cap so splash never hangs even if video fails or runs long
    _fallbackTimer = Timer(const Duration(milliseconds: 4100), _goNext);
    try {
      final ctrl = VideoPlayerController.asset('assets/videos/sakura_cute_splash.mp4');
      _ctrl = ctrl;
      await ctrl.initialize();
      if (!mounted || _navigated) {
        await ctrl.dispose();
        return;
      }
      await ctrl.setVolume(0);
      await ctrl.setLooping(false);
      ctrl.addListener(_onVideoTick);
      setState(() => _videoReady = true);
      await ctrl.play();
    } catch (_) {
      // Asset not bundled yet or decoder unavailable: show themed artwork briefly
      _fallbackTimer?.cancel();
      _fallbackTimer = Timer(const Duration(milliseconds: 900), _goNext);
    }
  }

  void _onVideoTick() {
    final c = _ctrl;
    if (c == null || !c.value.isInitialized) return;
    if (c.value.duration > Duration.zero && c.value.position >= c.value.duration) {
      _goNext();
    }
  }

  void _goNext() {
    if (_navigated || !mounted) return;
    _navigated = true;
    _fallbackTimer?.cancel();
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const AuthGate(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 300),
      ),
    );
  }

  @override
  void dispose() {
    _fallbackTimer?.cancel();
    _ctrl?.removeListener(_onVideoTick);
    _ctrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final palette = themeProv.currentPalette;
    final isDark = themeProv.isDark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GestureDetector(
        onTap: _goNext,
        behavior: HitTestBehavior.opaque,
        child: SharedLivingThemeBackground(
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Fallback / pre-init themed polaroid artwork
              AnimatedOpacity(
                opacity: _videoReady ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 220),
                child: SafeArea(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 156,
                          height: 156,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            border: Border.all(
                              color: palette.crispBorderColor(isDark),
                              width: 1.4,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.10),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Image.asset('assets/icon.png', fit: BoxFit.cover),
                        )
                            .animate()
                            .scale(duration: const Duration(milliseconds: 500), curve: Curves.easeOutBack)
                            .fadeIn(duration: const Duration(milliseconds: 400)),
                        const SizedBox(height: 24),
                        Text(
                          'Pages of Us',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.4,
                            color: palette.primaryText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'A sanctuary for two ✦',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontStyle: FontStyle.italic,
                            color: palette.secondaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Sakura video layer blended smoothly with the active theme
              if (_videoReady && _ctrl != null && _ctrl!.value.isInitialized)
                AnimatedOpacity(
                  opacity: 1.0,
                  duration: const Duration(milliseconds: 280),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _ctrl!.value.size.width,
                          height: _ctrl!.value.size.height,
                          child: VideoPlayer(_ctrl!),
                        ),
                      ),
                      // Subtle theme-matched bottom gradient + title so it feels part of the app
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              Colors.transparent,
                              palette.cardBackground.withValues(alpha: 0.72),
                            ],
                          ),
                        ),
                      ),
                      SafeArea(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 42),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Pages of Us',
                                  style: TextStyle(
                                    fontFamily: 'serif',
                                    fontSize: 26,
                                    fontWeight: FontWeight.bold,
                                    color: palette.primaryText,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'A sanctuary for two ✦',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontStyle: FontStyle.italic,
                                    color: palette.secondaryText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
