import 'package:flutter/material.dart';

/// Weekend's responsive breakpoint tokens.
///
/// Use these tokens for responsive layouts instead of hardcoded values.
/// Example: `MediaQuery.of(context).size.width >= WeekendBreakpoints.tablet`
class WeekendBreakpoints {
  /// Mobile portrait and small screens (< 600dp)
  static const double mobile = 600;

  /// Tablet portrait and small desktop (600dp - 900dp)
  static const double tablet = 900;

  /// Desktop and large tablet landscape (900dp - 1200dp)
  static const double desktop = 1200;

  /// Large desktop (> 1200dp)
  static const double largeDesktop = 1440;

  /// Returns the current breakpoint category for the given width.
  static BreakpointCategory categoryOf(double width) {
    if (width < mobile) return BreakpointCategory.mobile;
    if (width < tablet) return BreakpointCategory.tablet;
    if (width < desktop) return BreakpointCategory.desktop;
    if (width < largeDesktop) return BreakpointCategory.largeDesktop;
    return BreakpointCategory.extraLarge;
  }

  /// Returns true if the current width is at least the given breakpoint.
  static bool isAtLeast(double width, double breakpoint) => width >= breakpoint;

  /// Returns true if the current width is less than the given breakpoint.
  static bool isBelow(double width, double breakpoint) => width < breakpoint;
}

/// Breakpoint categories for responsive behavior.
enum BreakpointCategory {
  mobile,
  tablet,
  desktop,
  largeDesktop,
  extraLarge,
}

/// Extension for convenient breakpoint queries on BuildContext.
extension BreakpointQuery on BuildContext {
  double get width => MediaQuery.of(this).size.width;
  double get height => MediaQuery.of(this).size.height;

  BreakpointCategory get breakpoint => WeekendBreakpoints.categoryOf(width);

  bool get isMobile => breakpoint == BreakpointCategory.mobile;
  bool get isTablet => breakpoint == BreakpointCategory.tablet;
  bool get isDesktop => breakpoint == BreakpointCategory.desktop;
  bool get isLargeDesktop => breakpoint == BreakpointCategory.largeDesktop;

  bool isAtLeast(double bp) => WeekendBreakpoints.isAtLeast(width, bp);
  bool isBelow(double bp) => WeekendBreakpoints.isBelow(width, bp);
}