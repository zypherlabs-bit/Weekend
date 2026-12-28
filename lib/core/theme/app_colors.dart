import 'package:flutter/material.dart';

/// Weekend's brand and semantic colour system.
///
/// Every screen should read from `Theme.of(context).colorScheme` or these
/// constants rather than hardcoding a hex value, so Day / Night / Auto cannot
/// leave an unreadable surface behind.
class AppColors {
  // ---------------------------------------------------------------- brand
  static const Color sunsetCoral = Color(0xFFFF4B72);
  static const Color sunsetCoralDark = Color(0xFFE0385D);
  static const Color coralDeep = Color(0xFFD92F58);
  static const Color goldenPeach = Color(0xFFFF9966);
  static const Color goldenPeachLight = Color(0xFFFFB38A);
  static const Color violet = Color(0xFF8B5CF6);
  static const Color violetDeep = Color(0xFF6D3FD1);

  // ---------------------------------------------------------------- night
  static const Color midnightViolet = Color(0xFF1A1429);
  static const Color midnightVioletSurface = Color(0xFF231B38);
  static const Color midnightVioletCard = Color(0xFF2E244A);
  static const Color darkBackground = Color(0xFF0B0714);
  static const Color darkBackgroundAlt = Color(0xFF130B20);
  static const Color darkSurface = Color(0xFF171024);
  static const Color darkSurfaceVariant = Color(0xFF241A34);
  static const Color darkOnBackground = Color(0xFFF7F1FB);
  static const Color darkOnSurface = Color(0xFFF7F1FB);
  static const Color darkOnSurfaceVariant = Color(0xFFC9BBD5);

  // ----------------------------------------------------------------- day
  static const Color lightBackground = Color(0xFFF8F4F1);
  static const Color lightBackgroundAlt = Color(0xFFFFF9F5);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceVariant = Color(0xFFF3E9E4);
  static const Color lightOnBackground = Color(0xFF211A20);
  static const Color lightOnSurface = Color(0xFF211A20);
  static const Color lightOnSurfaceVariant = Color(0xFF6E5E68);

  // --------------------------------------------------------------- status
  /// Error / destructive accent. Used for destructive confirmations and
  /// failure states so they never rely on the primary coral, which is the
  /// app's action colour and must not read as "delete".
  static const Color errorRed = Color(0xFFE5484D);
  static const Color successGreen = Color(0xFF2E9E6B);
  static const Color warningAmber = Color(0xFFD98324);

  /// Presence / verification accent. Bright enough to sit on a photo scrim in
  /// both themes, which is why it is not the darker [successGreen].
  static const Color onlineGreen = Color(0xFF6FD08C);

  /// Builds the light [ColorScheme].
  static ColorScheme get lightScheme => const ColorScheme.light(
        primary: coralDeep,
        onPrimary: Colors.white,
        primaryContainer: Color(0xFFFFDCE2),
        onPrimaryContainer: Color(0xFF3F0013),
        secondary: violetDeep,
        onSecondary: Colors.white,
        secondaryContainer: Color(0xFFEDE2FF),
        onSecondaryContainer: Color(0xFF24103F),
        tertiary: Color(0xFFB55416),
        onTertiary: Colors.white,
        error: errorRed,
        onError: Colors.white,
        errorContainer: Color(0xFFFFDAD8),
        onErrorContainer: Color(0xFF410001),
        surface: lightSurface,
        onSurface: lightOnSurface,
        onSurfaceVariant: lightOnSurfaceVariant,
        surfaceContainerLowest: Color(0xFFFFFDFB),
        surfaceContainerLow: Color(0xCCFBF6F3),
        surfaceContainer: Color(0xCCF3E9E4),
        surfaceContainerHigh: Color(0xD9EFE3DD),
        surfaceContainerHighest: Color(0xE6F3E9E4),
        outline: Color(0xFFB9A7A0),
        outlineVariant: Color(0xFFE4D5CE),
        shadow: Color(0x33201A22),
        scrim: Color(0x99201A22),
        inverseSurface: darkSurface,
        onInverseSurface: darkOnSurface,
        inversePrimary: goldenPeachLight,
      );

  /// Builds the dark [ColorScheme].
  static ColorScheme get darkScheme => const ColorScheme.dark(
        primary: sunsetCoral,
        onPrimary: Colors.white,
        primaryContainer: Color(0xFF5B1230),
        onPrimaryContainer: Color(0xFFFFD9E1),
        secondary: Color(0xFFC5A7FF),
        onSecondary: Color(0xFF24103F),
        secondaryContainer: Color(0xFF35234F),
        onSecondaryContainer: Color(0xFFEADDFF),
        tertiary: goldenPeach,
        onTertiary: Color(0xFF2E1507),
        error: Color(0xFFFF6B6E),
        onError: Color(0xFF3A0004),
        errorContainer: Color(0xFF5C1216),
        onErrorContainer: Color(0xFFFFDAD8),
        surface: darkSurface,
        onSurface: darkOnSurface,
        onSurfaceVariant: darkOnSurfaceVariant,
        surfaceContainerLowest: Color(0xFF08040F),
        surfaceContainerLow: Color(0xB3110A1B),
        surfaceContainer: Color(0xCC171024),
        surfaceContainerHigh: Color(0xCC241A34),
        surfaceContainerHighest: Color(0xD92E2240),
        outline: Color(0xFF7E7088),
        outlineVariant: Color(0xFF3A2D48),
        shadow: Color(0xCC000000),
        scrim: Color(0xCC000000),
        inverseSurface: lightSurface,
        onInverseSurface: lightOnSurface,
        inversePrimary: coralDeep,
      );

  /// Light theme background colour.
  static const Color lightBackgroundColor = lightBackground;

  /// Dark theme background colour.
  static const Color darkBackgroundColor = darkBackground;
}