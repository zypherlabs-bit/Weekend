import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';

/// A styled dropdown button with consistent theming and accessibility support.
class WeekendDropdown<T> extends StatelessWidget {
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? label;
  final String? hint;
  final IconData? prefixIcon;
  final String? errorText;
  final bool enabled;
  final EdgeInsetsGeometry? contentPadding;

  const WeekendDropdown({
    super.key,
    required this.value,
    required this.items,
    this.onChanged,
    this.label,
    this.hint,
    this.prefixIcon,
    this.errorText,
    this.enabled = true,
    this.contentPadding,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasError = errorText != null && errorText!.isNotEmpty;
    final effectivePadding = contentPadding ??
        const EdgeInsets.symmetric(
          horizontal: WeekendSpacing.md,
          vertical: WeekendSpacing.sm,
        );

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
          const SizedBox(height: WeekendSpacing.xs),
        ],
        DropdownButtonFormField<T>(
          initialValue: value,
          items: items,
          onChanged: enabled ? onChanged : null,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
            ),
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, color: scheme.onSurfaceVariant, size: 20)
                : null,
            errorText: hasError ? errorText : null,
            errorStyle: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.errorRed,
            ),
            filled: true,
            fillColor: enabled
                ? scheme.surfaceContainerHighest
                : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
            contentPadding: effectivePadding,
            border: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: BorderSide(
                color: hasError
                    ? AppColors.errorRed
                    : scheme.outlineVariant,
                width: 1.5,
              ),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: BorderSide(
                color: hasError
                    ? AppColors.errorRed
                    : scheme.outlineVariant,
                width: 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: BorderSide(
                color: hasError
                    ? AppColors.errorRed
                    : scheme.primary,
                width: 2,
              ),
            ),
            disabledBorder: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: 0.5),
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: const BorderSide(
                color: AppColors.errorRed,
                width: 1.5,
              ),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: WeekendRadius.mdRadius,
              borderSide: const BorderSide(
                color: AppColors.errorRed,
                width: 2,
              ),
            ),
          ),
          style: theme.textTheme.bodyLarge?.copyWith(
            color: scheme.onSurface,
          ),
          dropdownColor: scheme.surface,
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: scheme.onSurfaceVariant,
          ),
          isExpanded: true,
          menuMaxHeight: 300,
        ),
      ],
    );
  }
}