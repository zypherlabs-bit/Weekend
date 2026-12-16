import 'package:flutter/material.dart';

import '../../../core/theme/app_radii.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../../widgets/weekend_design_system.dart';

/// A section header with title and optional action.
class WeekendSectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;
  final TextStyle? titleStyle;

  const WeekendSectionHeader({
    super.key,
    required this.title,
    this.action,
    this.titleStyle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style:
              titleStyle ??
              theme.textTheme.titleMedium?.copyWith(
                color: theme.colorScheme.onSurface,
                fontWeight: FontWeight.w700,
              ),
        ),
        if (action != null) action!,
      ],
    );
  }
}

/// A section container with header and content.
class WeekendSection extends StatelessWidget {
  final String title;
  final Widget child;
  final Widget? action;
  final EdgeInsetsGeometry? padding;
  final double spacing;
  final CrossAxisAlignment crossAxisAlignment;

  const WeekendSection({
    super.key,
    required this.title,
    required this.child,
    this.action,
    this.padding,
    this.spacing = WeekendSpacing.md,
    this.crossAxisAlignment = CrossAxisAlignment.start,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: crossAxisAlignment,
      children: [
        WeekendSectionHeader(title: title, action: action),
        const SizedBox(height: WeekendSpacing.sm),
        Padding(padding: padding ?? EdgeInsets.zero, child: child),
      ],
    );
  }
}

/// A detail row with icon, label, and value.
class WeekendDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final TextStyle? labelStyle;
  final TextStyle? valueStyle;
  final double iconSize;
  final Color? iconColor;

  const WeekendDetailRow({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.labelStyle,
    this.valueStyle,
    this.iconSize = 16,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: WeekendSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: iconSize,
            color: iconColor ?? theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: WeekendSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style:
                      labelStyle ??
                      TextStyle(
                        color: theme.colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.7,
                        ),
                        fontSize: 12,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style:
                      valueStyle ??
                      TextStyle(
                        color: theme.colorScheme.onSurface,
                        fontSize: 14,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A stat card with icon, label, and value.
class WeekendStatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  const WeekendStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.padding = const EdgeInsets.all(WeekendSpacing.lg),
    this.radius = WeekendRadius.lg,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return WeekendGlassCard(
      padding: padding,
      radius: radius,
      onTap: onTap,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(WeekendRadius.md),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: WeekendSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: WeekendSpacing.xxs),
                Text(
                  value,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: theme.colorScheme.onSurface,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
