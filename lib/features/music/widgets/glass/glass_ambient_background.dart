import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

/// Dynamic 60fps cover-art ambient gradient background for Music & Vault UI.
///
/// Extracts a harmonized two-hue palette (primary vibrant + secondary complement)
/// from a tiny downsampled 24x24 thumbnail decoded via [CachedNetworkImageProvider]
/// and caches results in memory by URL, eliminating expensive GPU [ImageFilter.blur]
/// passes while transitioning smoothly across track changes.
class GlassAmbientBackground extends StatefulWidget {
  final String? imageUrl;
  final Color fallbackColor;
  final Widget child;

  const GlassAmbientBackground({
    super.key,
    required this.fallbackColor,
    this.imageUrl,
    required this.child,
  });

  @override
  State<GlassAmbientBackground> createState() => _GlassAmbientBackgroundState();
}

class _GlassAmbientBackgroundState extends State<GlassAmbientBackground> {
  static const int _maxCacheEntries = 64;
  static final Map<String, _AmbientHuePair> _paletteCache = {};

  late _AmbientHuePair _activePair;
  String? _inFlightUrl;

  @override
  void initState() {
    super.initState();
    _syncPalette();
  }

  @override
  void didUpdateWidget(covariant GlassAmbientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl ||
        oldWidget.fallbackColor != widget.fallbackColor) {
      _syncPalette();
    }
  }

  void _syncPalette() {
    final fallbackPair = _derivePairFromColor(widget.fallbackColor);
    final url = widget.imageUrl?.trim();

    if (url == null || url.isEmpty) {
      _inFlightUrl = null;
      _activePair = fallbackPair;
      return;
    }

    final cached = _paletteCache[url];
    if (cached != null) {
      _inFlightUrl = null;
      _activePair = cached;
      return;
    }

    // Immediate smooth placeholder from fallback while thumbnail pixels decode.
    _activePair = fallbackPair;
    if (_inFlightUrl == url) return;
    _inFlightUrl = url;
    _extractPaletteFromUrl(url, fallbackPair);
  }

  Future<void> _extractPaletteFromUrl(
    String url,
    _AmbientHuePair fallbackPair,
  ) async {
    ImageStream? stream;
    ImageStreamListener? listener;
    try {
      final completer = Completer<ui.Image?>();
      final provider = ResizeImage(
        CachedNetworkImageProvider(url),
        width: 24,
        height: 24,
      );
      stream = provider.resolve(const ImageConfiguration(size: Size(24, 24)));
      listener = ImageStreamListener(
        (ImageInfo info, bool _) {
          if (!completer.isCompleted) {
            completer.complete(info.image);
          }
        },
        onError: (Object _, StackTrace? __) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
        },
      );
      stream.addListener(listener);

      final image = await completer.future.timeout(
        const Duration(seconds: 6),
        onTimeout: () => null,
      );
      if (image == null) return;

      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (bytes == null) return;

      final extracted = _computeTwoHuePalette(bytes.buffer.asUint8List(), fallbackPair);
      if (_paletteCache.length >= _maxCacheEntries) {
        _paletteCache.remove(_paletteCache.keys.first);
      }
      _paletteCache[url] = extracted;

      if (mounted && _inFlightUrl == url && widget.imageUrl?.trim() == url) {
        setState(() {
          _activePair = extracted;
        });
      }
    } catch (_) {
      // Keep graceful fallback pair on offline / decode errors.
    } finally {
      if (stream != null && listener != null) {
        stream.removeListener(listener);
      }
      if (_inFlightUrl == url) {
        _inFlightUrl = null;
      }
    }
  }

  static _AmbientHuePair _computeTwoHuePalette(
    List<int> rgba,
    _AmbientHuePair fallbackPair,
  ) {
    // 12 hue sectors (30° each) to separate dominant and contrasting color clusters.
    const sectorCount = 12;
    final rSum = List<double>.filled(sectorCount, 0);
    final gSum = List<double>.filled(sectorCount, 0);
    final bSum = List<double>.filled(sectorCount, 0);
    final weightSum = List<double>.filled(sectorCount, 0);

    for (var i = 0; i + 3 < rgba.length; i += 4) {
      final r = rgba[i];
      final g = rgba[i + 1];
      final b = rgba[i + 2];
      final a = rgba[i + 3];
      if (a < 160) continue;

      final maxC = math.max(r, math.max(g, b));
      final minC = math.min(r, math.min(g, b));
      if (maxC < 26 || minC > 236) continue;

      final hsl = HSLColor.fromColor(Color.fromARGB(255, r, g, b));
      final sector = ((hsl.hue / 30.0).floor()) % sectorCount;

      // Favor saturated, mid-luminance hues that glow cleanly on dark surfaces.
      final lumaBalance = 1.0 - (hsl.lightness - 0.48).abs() * 1.4;
      final weight = (0.35 + hsl.saturation * 1.6) * lumaBalance.clamp(0.2, 1.0);

      rSum[sector] += r * weight;
      gSum[sector] += g * weight;
      bSum[sector] += b * weight;
      weightSum[sector] += weight;
    }

    int bestIdx = -1;
    double bestWeight = 0;
    for (var s = 0; s < sectorCount; s++) {
      if (weightSum[s] > bestWeight) {
        bestWeight = weightSum[s];
        bestIdx = s;
      }
    }

    if (bestIdx == -1 || bestWeight <= 0) {
      return fallbackPair;
    }

    final primaryRaw = Color.fromARGB(
      255,
      (rSum[bestIdx] / bestWeight).round().clamp(0, 255),
      (gSum[bestIdx] / bestWeight).round().clamp(0, 255),
      (bSum[bestIdx] / bestWeight).round().clamp(0, 255),
    );
    final primary = _tuneGlowColor(primaryRaw, minL: 0.30, maxL: 0.56);

    int secondIdx = -1;
    double secondWeight = 0;
    for (var s = 0; s < sectorCount; s++) {
      if (s == bestIdx) continue;
      final diff = (s - bestIdx).abs();
      final circularDiff = math.min(diff, sectorCount - diff);
      if (circularDiff >= 2 && weightSum[s] > secondWeight) {
        secondWeight = weightSum[s];
        secondIdx = s;
      }
    }

    if (secondIdx == -1) {
      for (var s = 0; s < sectorCount; s++) {
        if (s != bestIdx && weightSum[s] > secondWeight) {
          secondWeight = weightSum[s];
          secondIdx = s;
        }
      }
    }

    final Color secondary;
    if (secondIdx != -1 && secondWeight > bestWeight * 0.14) {
      final secondRaw = Color.fromARGB(
        255,
        (rSum[secondIdx] / secondWeight).round().clamp(0, 255),
        (gSum[secondIdx] / secondWeight).round().clamp(0, 255),
        (bSum[secondIdx] / secondWeight).round().clamp(0, 255),
      );
      secondary = _tuneGlowColor(secondRaw, minL: 0.24, maxL: 0.48);
    } else {
      final hsl = HSLColor.fromColor(primary);
      secondary = hsl
          .withHue((hsl.hue + 38) % 360)
          .withLightness((hsl.lightness * 0.82).clamp(0.20, 0.44))
          .toColor();
    }

    return _AmbientHuePair(primary: primary, secondary: secondary);
  }

  static Color _tuneGlowColor(
    Color color, {
    required double minL,
    required double maxL,
  }) {
    final hsl = HSLColor.fromColor(color);
    final sat = hsl.saturation < 0.20
        ? (hsl.saturation * 1.15).clamp(0.08, 0.25)
        : hsl.saturation.clamp(0.32, 0.84);
    final light = hsl.lightness.clamp(minL, maxL);
    return hsl.withSaturation(sat).withLightness(light).toColor();
  }

  static _AmbientHuePair _derivePairFromColor(Color base) {
    final primary = _tuneGlowColor(base, minL: 0.30, maxL: 0.54);
    final hsl = HSLColor.fromColor(primary);
    final secondary = hsl
        .withHue((hsl.hue + 34) % 360)
        .withLightness((hsl.lightness * 0.80).clamp(0.20, 0.42))
        .toColor();
    return _AmbientHuePair(primary: primary, secondary: secondary);
  }

  @override
  Widget build(BuildContext context) {
    final primary = _activePair.primary;
    final secondary = _activePair.secondary;
    final midTone = Color.lerp(const Color(0xFF0A090F), primary, 0.14)!;
    final deepBase = Color.lerp(const Color(0xFF06060A), secondary, 0.12)!;

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(deepBase, primary, 0.46)!,
                  midTone,
                  Color.lerp(deepBase, secondary, 0.34)!,
                  deepBase,
                ],
                stops: const [0.0, 0.36, 0.72, 1.0],
              ),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Upper-left radial bloom echoing cover highlight
                AnimatedContainer(
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(-0.55, -0.62),
                      radius: 1.05,
                      colors: [
                        primary.withValues(alpha: 0.38),
                        primary.withValues(alpha: 0.12),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.52, 1.0],
                    ),
                  ),
                ),
                // Lower-right secondary harmonic wash
                AnimatedContainer(
                  duration: const Duration(milliseconds: 550),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.68, 0.58),
                      radius: 1.10,
                      colors: [
                        secondary.withValues(alpha: 0.30),
                        secondary.withValues(alpha: 0.08),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.48, 1.0],
                    ),
                  ),
                ),
                // Soft legibility vignette ensuring white text & controls stay crisp
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.20),
                        Colors.black.withValues(alpha: 0.38),
                        Colors.black.withValues(alpha: 0.62),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _AmbientHuePair {
  final Color primary;
  final Color secondary;

  const _AmbientHuePair({
    required this.primary,
    required this.secondary,
  });
}
