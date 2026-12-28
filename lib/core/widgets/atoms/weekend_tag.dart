import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled tag/chip for displaying categorical information.
class WeekendTag extends StatelessWidget {
  final String label;
  final bool highlighted;
  final IconData? leadingIcon;
  final VoidCallback? onTap;
  final VoidCallback? onDeleted;

  const WeekendTag({
    super.key,
    required this.label,
    this.highlighted = false,
    this.leadingIcon,
    this.onTap,
    this.onDeleted,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final bgColor = highlighted
        ? scheme.primary.withValues(alpha: 0.14)
        : scheme.surfaceContainerHighest;
    final borderColor = highlighted
        ? scheme.primary.withValues(alpha: 0.5)
        : scheme.outlineVariant;
    final textColor = highlighted ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: onTap != null || onDeleted != null,
      selected: highlighted,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: WeekendRadius.pillRadius,
          child: AnimatedContainer(
            duration: AppMotion.quick,
            curve: AppMotion.curve,
            // Interactive tags keep a 48dp tap target (F-010).
            constraints: (onTap != null || onDeleted != null)
                ? const BoxConstraints(minHeight: 48)
                : null,
            alignment: (onTap != null || onDeleted != null)
                ? Alignment.center
                : null,
            padding: const EdgeInsets.symmetric(
              horizontal: WeekendSpacing.md,
              vertical: WeekendSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: WeekendRadius.pillRadius,
              border: Border.all(color: borderColor),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingIcon != null) ...[
                  Icon(leadingIcon, size: 14, color: textColor),
                  const SizedBox(width: WeekendSpacing.xs),
                ],
                Text(
                  label,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: textColor,
                    fontWeight: highlighted ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                if (onDeleted != null) ...[
                  const SizedBox(width: WeekendSpacing.xs),
                  Semantics(
                    button: true,
                    label: 'Remove $label',
                    child: GestureDetector(
                      onTap: onDeleted,
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: Center(
                          child: Icon(
                            Icons.close_rounded,
                            size: 14,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A collection of tags with optional highlighting for common items.
class WeekendTagGroup extends StatelessWidget {
  final List<WeekendTagData> tags;
  final Set<String> highlightedLabels;
  final double spacing;
  final double runSpacing;
  final VoidCallback? onTagTap;

  const WeekendTagGroup({
    super.key,
    required this.tags,
    this.highlightedLabels = const {},
    this.spacing = WeekendSpacing.sm,
    this.runSpacing = WeekendSpacing.sm,
    this.onTagTap,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: spacing,
      runSpacing: runSpacing,
      children: tags.map((tag) {
        final isHighlighted = highlightedLabels.contains(tag.label);
        return WeekendTag(
          label: tag.label,
          highlighted: isHighlighted,
          leadingIcon: tag.icon,
          onTap: () => onTagTap?.call(),
        );
      }).toList(),
    );
  }
}

class WeekendTagData {
  final String label;
  final IconData? icon;

  const WeekendTagData({required this.label, this.icon});
}
