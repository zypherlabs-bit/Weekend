import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled checkbox with consistent theming and accessibility support.
class WeekendCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool?>? onChanged;
  final String label;
  final String? description;
  final bool tristate;
  final bool? tristateValue;
  final bool enabled;

  const WeekendCheckbox({
    super.key,
    required this.value,
    this.onChanged,
    required this.label,
    this.description,
    this.tristate = false,
    this.tristateValue,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isEnabled = enabled && onChanged != null;
    final isTristate = tristate && tristateValue == null;

    return Semantics(
      checked: value,
      button: true,
      enabled: isEnabled,
      label: label,
      child: InkWell(
        onTap: isEnabled ? () => onChanged?.call(!value) : null,
        borderRadius: WeekendRadius.smRadius,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.all(WeekendSpacing.sm),
          child: Row(
            children: [
              // Checkbox indicator
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: WeekendRadius.smRadius,
                  border: Border.all(
                    color: value
                        ? AppColors.sunsetCoral
                        : isTristate
                        ? AppColors.sunsetCoral
                        : isEnabled
                        ? scheme.outlineVariant
                        : scheme.outlineVariant.withValues(alpha: 0.5),
                    width: 2,
                  ),
                  color: value
                      ? AppColors.sunsetCoral
                      : isTristate
                      ? AppColors.sunsetCoral.withValues(alpha: 0.15)
                      : isEnabled
                      ? Colors.transparent
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.1),
                ),
                child: value
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 16,
                      )
                    : isTristate
                    ? Container(
                        width: 10,
                        height: 2,
                        margin: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: AppColors.sunsetCoral,
                          borderRadius: BorderRadius.all(Radius.circular(1)),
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
            ],
          ),
        ),
      ),
    );
  }
}

/// A group of checkboxes for multiple selection.
class WeekendCheckboxGroup<T> extends StatelessWidget {
  final Set<T> values;
  final ValueChanged<Set<T>>? onChanged;
  final List<WeekendCheckboxOption<T>> options;
  final String? label;
  final Axis direction;
  final double spacing;

  const WeekendCheckboxGroup({
    super.key,
    required this.values,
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
              child: WeekendCheckbox(
                value: values.contains(option.value),
                onChanged: onChanged != null
                    ? (checked) {
                        final newValues = Set<T>.from(values);
                        if (checked == true) {
                          newValues.add(option.value);
                        } else {
                          newValues.remove(option.value);
                        }
                        onChanged?.call(newValues);
                      }
                    : null,
                label: option.label,
                description: option.description,
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class WeekendCheckboxOption<T> {
  final T value;
  final String label;
  final String? description;

  const WeekendCheckboxOption({
    required this.value,
    required this.label,
    this.description,
  });
}
