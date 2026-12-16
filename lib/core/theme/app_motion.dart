import 'package:flutter/material.dart';

/// Weekend's animation duration and curve tokens.
class AppMotion {
  static const Duration quick = Duration(milliseconds: 140);
  static const Duration standard = Duration(milliseconds: 240);
  static const Duration gentle = Duration(milliseconds: 380);
  static const Curve curve = Curves.easeOutCubic;

  /// Page transition duration.
  static const Duration pageTransition = standard;

  /// Bottom sheet animation duration.
  static const Duration bottomSheet = standard;

  /// Dialog animation duration.
  static const Duration dialog = standard;

  /// Toast/snackbar animation duration.
  static const Duration snackbar = standard;
}
