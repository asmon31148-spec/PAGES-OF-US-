import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app_colors.dart';
import 'models/theme_palette.dart';
import 'theme_registry.dart';

class AppTheme {
  /// Builds a dynamic [ThemeData] synchronized with the active [ThemePalette]
  /// so Material widgets (buttons, tabs, dialogs, inputs, snackbars) match
  /// the couple's selected theme instead of clashing with static colors.
  static ThemeData fromPalette(ThemePalette palette, {required bool isDark}) {
    final borderColor = palette.crispBorderColor(isDark);
    final onAccent = palette.onAccentText;

    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: palette.canvasBackground,
      dividerColor: borderColor,
      colorScheme: ColorScheme(
        brightness: isDark ? Brightness.dark : Brightness.light,
        primary: palette.accentColor,
        onPrimary: onAccent,
        secondary: palette.iconColor,
        onSecondary: ThemePalette.contrastTextOn(palette.iconColor),
        error: const Color(0xFFEF4444),
        onError: Colors.white,
        surface: palette.cardBackground,
        onSurface: palette.primaryText,
      ),
      cardTheme: CardThemeData(
        color: palette.cardBackground,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide(color: borderColor, width: 1),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        iconTheme: IconThemeData(color: palette.primaryText),
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        ),
        titleTextStyle: TextStyle(
          color: palette.primaryText,
          fontSize: 24,
          fontWeight: FontWeight.bold,
        ),
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: palette.flatSurfaceColor(isDark),
        surfaceTintColor: Colors.transparent,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 1),
        ),
        textStyle: TextStyle(
          color: palette.primaryText,
          fontSize: 13.5,
          fontWeight: FontWeight.w500,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: palette.flatSurfaceColor(isDark),
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return onAccent;
          }
          return palette.secondaryText;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return palette.accentColor;
          }
          return palette.mutedTrackColor(isDark);
        }),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: palette.accentColor,
          foregroundColor: onAccent,
          disabledBackgroundColor: palette.mutedTrackColor(isDark),
          disabledForegroundColor: palette.secondaryText,
          elevation: 0,
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: palette.accentColor,
          shape: const StadiumBorder(),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: palette.primaryText,
          side: BorderSide(color: borderColor),
          minimumSize: const Size(0, 46),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: palette.cardBackground,
        titleTextStyle: TextStyle(
          color: palette.primaryText,
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
        contentTextStyle: TextStyle(
          color: palette.secondaryText,
          fontSize: 14,
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: palette.flatSurfaceColor(isDark),
        contentTextStyle: TextStyle(color: palette.primaryText, fontWeight: FontWeight.w500),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: borderColor),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: palette.accentColor,
        unselectedLabelColor: palette.secondaryText,
        indicatorColor: palette.accentColor,
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: TextStyle(color: palette.secondaryText),
        labelStyle: TextStyle(color: palette.secondaryText),
      ),
      textTheme: TextTheme(
        bodyLarge: TextStyle(color: palette.primaryText),
        bodyMedium: TextStyle(color: palette.primaryText),
        bodySmall: TextStyle(color: palette.secondaryText),
        headlineMedium: TextStyle(
          color: palette.primaryText,
          fontWeight: FontWeight.bold,
          fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
        ),
        titleLarge: TextStyle(
          color: palette.primaryText,
          fontWeight: FontWeight.bold,
          fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
        ),
        titleMedium: TextStyle(
          color: palette.primaryText,
          fontWeight: FontWeight.w600,
          fontFamily: palette.useSerifHeadings ? 'Georgia' : null,
        ),
      ),
    );
  }

  static ThemeData light() => fromPalette(ThemeRegistry.simpleBlackAndWhite.lightPalette, isDark: false);

  static ThemeData dark() => fromPalette(ThemeRegistry.simpleBlackAndWhite.darkPalette, isDark: true);
}
