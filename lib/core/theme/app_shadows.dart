import 'package:flutter/material.dart';

/// Weekend's elevation and shadow tokens.
class AppShadows {
  /// Glass surface shadow (used by `WeekendGlass`).
  static const BoxShadow glassShadow = BoxShadow(
    color: Color(0x4C000000), // 30% black
    blurRadius: 24,
    offset: Offset(0, 10),
  );

  /// Light theme glass shadow.
  static const BoxShadow glassShadowLight = BoxShadow(
    color: Color(0x14201A22), // 8% dark
    blurRadius: 24,
    offset: Offset(0, 10),
  );

  /// Dark theme glass shadow.
  static const BoxShadow glassShadowDark = BoxShadow(
    color: Color(0x4C000000), // 30% black
    blurRadius: 24,
    offset: Offset(0, 10),
  );

  /// Button primary shadow.
  static const BoxShadow primaryButtonShadow = BoxShadow(
    color: Color(0x47FF4B72), // 28% sunsetCoral
    blurRadius: 22,
    offset: Offset(0, 10),
  );

  /// SnackBar elevation.
  static const double snackBarElevation = 0;

  /// Bottom sheet elevation.
  static const double bottomSheetElevation = 0;

  /// Dialog elevation.
  static const double dialogElevation = 0;

  /// Card elevation (flat cards).
  static const double cardElevation = 0;

  /// AppBar elevation.
  static const double appBarElevation = 0;

  /// FAB elevation.
  static const double fabElevation = 0;
}
