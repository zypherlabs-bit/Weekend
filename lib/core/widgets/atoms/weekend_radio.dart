import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled radio button with consistent theming and accessibility support.
class WeekendRadio<T> extends StatelessWidget {
  final T value;
  final T? groupValue;
  final ValueChanged<T?>? onChanged;
  final String label;
  final String? description;
  final IconData? leadingIcon;
  final bool enabled;

  const WeekendRadio({
    super.key,
    required this.value,
    required this.groupValue,
    this.onChanged,
    required this.label,
    this.description,
    this.leadingIcon,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isSelected = value == groupValue;
    final isEnabled = enabled && onChanged != null;

    return Semantics(
      selected: isSelected,
      button: true,
      enabled: isEnabled,
      label: label,
      child: InkWell(
        onTap: isEnabled ? () => onChanged?.call(value) : null,
        borderRadius: WeekendRadius.mdRadius,
        child: Container(
          padding: const EdgeInsets.all(WeekendSpacing.md),
          decoration: BoxDecoration(
            borderRadius: WeekendRadius.mdRadius,
            border: Border.all(
              color: isSelected
                  ? AppColors.sunsetCoral
                  : isEnabled
                  ? scheme.outlineVariant
                  : scheme.outlineVariant.withValues(alpha: 0.5),
              width: isSelected ? 2 : 1.5,
            ),
            color: isSelected
                ? AppColors.sunsetCoral.withValues(alpha: 0.08)
                : isEnabled
                ? scheme.surfaceContainerHighest.withValues(alpha: 0.3)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.1),
          ),
          child: Row(
            children: [
              // Radio indicator
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected
                        ? AppColors.sunsetCoral
                        : isEnabled
                        ? scheme.outlineVariant
                        : scheme.outlineVariant.withValues(alpha: 0.5),
                    width: 2,
                  ),
                ),
                child: isSelected
                    ? Center(
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: const BoxDecoration(
                            color: AppColors.sunsetCoral,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: WeekendSpacing.md),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: isEnabled
                            ? scheme.onSurface
                            : scheme.onSurface.withValues(alpha: 0.5),
                        fontWeight: isSelected
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    if (description != null) ...[
                      const SizedBox(height: WeekendSpacing.xxs),
                      Text(
                        description!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isEnabled
                              ? scheme.onSurfaceVariant
                              : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              // Leading icon (optional)
              if (leadingIcon != null) ...[
                const SizedBox(width: WeekendSpacing.md),
                Icon(
                  leadingIcon,
                  color: isSelected
                      ? AppColors.sunsetCoral
                      : isEnabled
                      ? scheme.onSurfaceVariant
                      : scheme.onSurfaceVariant.withValues(alpha: 0.5),
                  size: 20,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A group of radio buttons for single selection.
class WeekendRadioGroup<T> extends StatelessWidget {
  final T? value;
  final ValueChanged<T?>? onChanged;
  final List<WeekendRadioOption<T>> options;
  final String? label;
  final Axis direction;
  final double spacing;

  const WeekendRadioGroup({
    super.key,
    required this.value,
    this.onChanged,
    required this.options,
    this.label,
    this.direction = Axis.vertical,
    this.spacing = WeekendSpacing.md,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null) ...[
          Text(
            label!,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: WeekendSpacing.sm),
        ],
        Flex(
          direction: direction,
          mainAxisSize: MainAxisSize.min,
          children: options.asMap().entries.map((entry) {
            final index = entry.key;
            final option = entry.value;
            return Padding(
              padding: direction == Axis.vertical
                  ? EdgeInsets.only(
                      bottom: index < options.length - 1 ? spacing : 0,
                    )
                  : EdgeInsets.only(
                      right: index < options.length - 1 ? spacing : 0,
                    ),
              child: WeekendRadio<T>(
                value: option.value,
                groupValue: value,
                onChanged: onChanged,
                label: option.label,
                description: option.description,
                leadingIcon: option.leadingIcon,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class WeekendRadioOption<T> {
  final T value;
  final String label;
  final String? description;
  final IconData? leadingIcon;

  const WeekendRadioOption({
    required this.value,
    required this.label,
    this.description,
    this.leadingIcon,
  });
}
