import 'package:flutter/material.dart';

import '../../theme/app_motion.dart';
import '../../theme/app_radii.dart';

/// Selectable chip used for filters, interests, and appearance presets.
class WeekendChip extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;
  final String? semanticsLabel;
  final Color? selectedColor;
  final Color? unselectedColor;

  const WeekendChip({
    super.key,
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
    this.semanticsLabel,
    this.selectedColor,
    this.unselectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fg = selected
        ? (selectedColor ?? theme.colorScheme.primary)
        : (unselectedColor ?? theme.colorScheme.onSurfaceVariant);

    return Semantics(
      button: onTap != null,
      selected: selected,
      label: semanticsLabel ?? label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: WeekendRadius.pillRadius,
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.quick,
            curve: AppMotion.curve,
            // Interactive chips keep a 48dp tap target (F-010); display-only
            // chips (onTap null) keep their compact visual size.
            constraints: onTap != null
                ? const BoxConstraints(minHeight: 48)
                : null,
            alignment: onTap != null ? Alignment.center : null,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? theme.colorScheme.primary.withValues(alpha: 0.14)
                  : (theme.brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.white.withValues(alpha: 0.68)),
              borderRadius: WeekendRadius.pillRadius,
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary.withValues(alpha: 0.55)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16, color: fg),
                  const SizedBox(width: 7),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
