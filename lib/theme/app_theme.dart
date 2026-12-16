import 'package:flutter/material.dart';

import '../core/theme/weekend_theme.dart';
import '../core/theme/app_colors.dart';

/// Weekend's brand and semantic colour system.
///
/// This file now delegates to the central theme in `lib/core/theme/`.
/// It is kept for backward compatibility with existing imports.
class AppTheme {
  // ---------------------------------------------------------------- brand
  static const Color sunsetCoral = AppColors.sunsetCoral;
  static const Color sunsetCoralDark = AppColors.sunsetCoralDark;
  static const Color coralDeep = AppColors.coralDeep;
  static const Color goldenPeach = AppColors.goldenPeach;
  static const Color goldenPeachLight = AppColors.goldenPeachLight;
  static const Color violet = AppColors.violet;
  static const Color violetDeep = AppColors.violetDeep;

  // ---------------------------------------------------------------- night
  static const Color midnightViolet = AppColors.midnightViolet;
  static const Color midnightVioletSurface = AppColors.midnightVioletSurface;
  static const Color midnightVioletCard = AppColors.midnightVioletCard;
  static const Color darkBackground = AppColors.darkBackground;
  static const Color darkBackgroundAlt = AppColors.darkBackgroundAlt;
  static const Color darkSurface = AppColors.darkSurface;
  static const Color darkSurfaceVariant = AppColors.darkSurfaceVariant;
  static const Color darkOnBackground = AppColors.darkOnBackground;
  static const Color darkOnSurface = AppColors.darkOnSurface;
  static const Color darkOnSurfaceVariant = AppColors.darkOnSurfaceVariant;

  // ----------------------------------------------------------------- day
  static const Color lightBackground = AppColors.lightBackground;
  static const Color lightBackgroundAlt = AppColors.lightBackgroundAlt;
  static const Color lightSurface = AppColors.lightSurface;
  static const Color lightSurfaceVariant = AppColors.lightSurfaceVariant;
  static const Color lightOnBackground = AppColors.lightOnBackground;
  static const Color lightOnSurface = AppColors.lightOnSurface;
  static const Color lightOnSurfaceVariant = AppColors.lightOnSurfaceVariant;

  // --------------------------------------------------------------- status
  static const Color errorRed = AppColors.errorRed;
  static const Color successGreen = AppColors.successGreen;
  static const Color warningAmber = AppColors.warningAmber;
  static const Color onlineGreen = AppColors.onlineGreen;

  /// Light theme.
  static ThemeData get lightTheme => WeekendTheme.light();

  /// Dark theme.
  static ThemeData get darkTheme => WeekendTheme.dark();

  /// Spacing tokens (delegated to central).
  static const double spacingXxs = WeekendSpacing.xxs;
  static const double spacingXs = WeekendSpacing.xs;
  static const double spacingSm = WeekendSpacing.sm;
  static const double spacingMd = WeekendSpacing.md;
  static const double spacingLg = WeekendSpacing.lg;
  static const double spacingXl = WeekendSpacing.xl;
  static const double spacingXxl = WeekendSpacing.xxl;
  static const double spacingXxxl = WeekendSpacing.xxxl;
  static const double spacingHuge = WeekendSpacing.huge;

  /// Radius tokens (delegated to central).
  static const double radiusXs = WeekendRadius.xs;
  static const double radiusSm = WeekendRadius.sm;
  static const double radiusMd = WeekendRadius.md;
  static const double radiusLg = WeekendRadius.lg;
  static const double radiusXl = WeekendRadius.xl;
  static const double radiusPill = WeekendRadius.pill;

  /// Motion tokens (delegated to central).
  static const Duration motionQuick = Duration(milliseconds: 140);
  static const Duration motionStandard = Duration(milliseconds: 240);
  static const Duration motionGentle = Duration(milliseconds: 380);
  static const Curve motionCurve = Curves.easeOutCubic;
}

/// Spacing tokens — use `WeekendSpacing` from `lib/core/theme/app_spacing.dart` directly.
@Deprecated('Use WeekendSpacing from lib/core/theme/app_spacing.dart')
class WeekendSpacing {
  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double xxxl = 32;
  static const double huge = 48;
}

/// Radius tokens — use `WeekendRadius` from `lib/core/theme/app_radii.dart` directly.
@Deprecated('Use WeekendRadius from lib/core/theme/app_radii.dart')
class WeekendRadius {
  static const double xs = 8;
  static const double sm = 12;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 26;
  static const double pill = 999;
}

/// Motion tokens — use `AppMotion` from `lib/core/theme/app_motion.dart` directly.
@Deprecated('Use AppMotion from lib/core/theme/app_motion.dart')
class WeekendMotion {
  static const Duration quick = Duration(milliseconds: 140);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration gentle = Duration(milliseconds: 380);
  static const Curve curve = Curves.easeOutCubic;
}
