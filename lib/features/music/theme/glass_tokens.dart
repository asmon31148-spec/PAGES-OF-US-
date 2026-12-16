import 'package:flutter/material.dart';

/// Design tokens for Apple iOS 26 Liquid Glass styling
/// Following the Antigravity Liquid Glass UI Guide
class GlassTokens {
  // Zero-blur crisp surface tokens (prevents hazy wash & color suppression)
  static const double blurNormal = 0.0;
  static const double blurStrong = 0.0;

  // Solid elevated surface tint & crisp border
  static const Color glassTint = Color(0xFF171A23);
  static final Color glassBorder = Colors.white.withValues(alpha: 0.14);
  static const double borderWidth = 1.0;

  static const LinearGradient glassGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0xFF1A1E28),
      Color(0xFF151821),
    ],
  );

  // Border gradient (bright edge catching light at top-left)
  static final LinearGradient borderGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Colors.white.withValues(alpha: 0.45),
      Colors.white.withValues(alpha: 0.12),
    ],
  );

  // Radii
  static const double radiusCard = 20.0;
  static const double radiusSheet = 28.0;
  static const double radiusPill = 999.0;

  // Soft floating shadow
  static final BoxShadow softShadow = BoxShadow(
    color: Colors.black.withValues(alpha: 0.25),
    blurRadius: 24,
    offset: const Offset(0, 8),
  );

  // Surfaces & animation
  static const Color surfaceDark = Color(0xFF07100B);
  static const Color surfaceLight = Color(0xFF111E16);
  static const Duration animNormal = Duration(milliseconds: 300);

  // Colors
  static const Color textPrimary = Colors.white;
  static const Color textSecondary = Color(0xA6FFFFFF);
  static const Color textMuted = Color(0x66FFFFFF);
  static const Color accent = Color(0xFFE07A5F);
  static const Color accentTerra = Color(0xFFE07A5F);
  static const Color accentEmerald = Color(0xFF10B981);

  // Typography
  static const TextStyle largeTitle = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: textPrimary,
    letterSpacing: -0.5,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: textPrimary,
    letterSpacing: -0.2,
  );

  static const TextStyle subtitle = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    color: textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w400,
    color: textPrimary,
  );

  static final TextStyle caption = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w500,
    color: textSecondary,
  );
}
