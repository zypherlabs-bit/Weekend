import 'package:flutter/material.dart';

/// Weekend's typography scale.
///
/// All text styles are tuned here and read via `theme.textTheme`.
/// Never hardcode font sizes in screens.
class AppTypography {
  /// Builds the complete [TextTheme] for the given [ColorScheme].
  static TextTheme build(ColorScheme scheme) {
    final base = ThemeData.light().textTheme;
    return base.copyWith(
      displayLarge: _tuned(
        base.displayLarge,
        size: 54,
        weight: FontWeight.w700,
        height: 1.05,
        letterSpacing: -1.4,
        color: scheme.onSurface,
      ),
      displayMedium: _tuned(
        base.displayMedium,
        size: 42,
        weight: FontWeight.w700,
        height: 1.08,
        letterSpacing: -1.0,
        color: scheme.onSurface,
      ),
      displaySmall: _tuned(
        base.displaySmall,
        size: 34,
        weight: FontWeight.w700,
        height: 1.12,
        letterSpacing: -0.7,
        color: scheme.onSurface,
      ),
      headlineLarge: _tuned(
        base.headlineLarge,
        size: 30,
        weight: FontWeight.w700,
        height: 1.16,
        letterSpacing: -0.6,
        color: scheme.onSurface,
      ),
      headlineMedium: _tuned(
        base.headlineMedium,
        size: 25,
        weight: FontWeight.w700,
        height: 1.20,
        letterSpacing: -0.4,
        color: scheme.onSurface,
      ),
      headlineSmall: _tuned(
        base.headlineSmall,
        size: 21,
        weight: FontWeight.w700,
        height: 1.24,
        letterSpacing: -0.2,
        color: scheme.onSurface,
      ),
      titleLarge: _tuned(
        base.titleLarge,
        size: 20,
        weight: FontWeight.w700,
        height: 1.25,
        color: scheme.onSurface,
      ),
      titleMedium: _tuned(
        base.titleMedium,
        size: 16,
        weight: FontWeight.w600,
        height: 1.30,
        color: scheme.onSurface,
      ),
      titleSmall: _tuned(
        base.titleSmall,
        size: 14,
        weight: FontWeight.w600,
        height: 1.30,
        color: scheme.onSurface,
      ),
      bodyLarge: _tuned(
        base.bodyLarge,
        size: 16,
        weight: FontWeight.w400,
        height: 1.50,
        color: scheme.onSurface,
      ),
      bodyMedium: _tuned(
        base.bodyMedium,
        size: 14,
        weight: FontWeight.w400,
        height: 1.48,
        color: scheme.onSurface,
      ),
      bodySmall: _tuned(
        base.bodySmall,
        size: 12,
        weight: FontWeight.w400,
        height: 1.42,
        color: scheme.onSurfaceVariant,
      ),
      labelLarge: _tuned(
        base.labelLarge,
        size: 15,
        weight: FontWeight.w600,
        height: 1.20,
        color: scheme.onSurface,
      ),
      labelMedium: _tuned(
        base.labelMedium,
        size: 12,
        weight: FontWeight.w600,
        height: 1.20,
        color: scheme.onSurfaceVariant,
      ),
      labelSmall: _tuned(
        base.labelSmall,
        size: 11,
        weight: FontWeight.w500,
        height: 1.18,
        color: scheme.onSurfaceVariant,
      ),
    );
  }

  static TextStyle? _tuned(
    TextStyle? style, {
    required double size,
    required FontWeight weight,
    double? height,
    double? letterSpacing,
    required Color color,
  }) {
    return style?.copyWith(
      fontSize: size,
      fontWeight: weight,
      height: height,
      letterSpacing: letterSpacing,
      color: color,
    );
  }
}
