import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';

/// Semantic badge type for different use cases.
enum WeekendBadgeType {
  verified,
  online,
  match,
  newMessage,
  spotlight,
  custom,
}

/// Semantic badge for verification, online status, match status, etc.
class WeekendBadge extends StatelessWidget {
  final WeekendBadgeType? type;
  final String? label;
  final IconData? icon;
  final Color? color;
  final Color? backgroundColor;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const WeekendBadge({
    super.key,
    this.type,
    this.label,
    this.icon,
    this.color,
    this.backgroundColor,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : assert(type != null || (label != null && icon != null),
            'Either type or both label and icon must be provided');

  const WeekendBadge.verified({
    super.key,
    this.label = 'Verified',
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : type = WeekendBadgeType.verified,
       icon = Icons.verified_rounded,
       color = AppColors.onlineGreen,
       backgroundColor = null;

  const WeekendBadge.online({
    super.key,
    this.label = 'Online',
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : type = WeekendBadgeType.online,
       icon = Icons.circle,
       color = AppColors.onlineGreen,
       backgroundColor = null;

  const WeekendBadge.match({
    super.key,
    this.label = 'Match',
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : type = WeekendBadgeType.match,
       icon = Icons.favorite_rounded,
       color = AppColors.sunsetCoral,
       backgroundColor = null;

  const WeekendBadge.spotlight({
    super.key,
    this.label = 'Spotlight',
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : type = WeekendBadgeType.spotlight,
       icon = Icons.star_rounded,
       color = AppColors.goldenPeach,
       backgroundColor = null;

  const WeekendBadge.newMessage({
    super.key,
    required int count,
    this.fontSize = 10,
    this.padding = const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  }) : type = WeekendBadgeType.newMessage,
       label = count > 99 ? '99+' : '$count',
       icon = null,
       color = Colors.white,
       backgroundColor = AppColors.sunsetCoral;

  const WeekendBadge.custom({
    super.key,
    required this.label,
    required this.icon,
    required this.color,
    this.backgroundColor,
    this.fontSize = 11,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  }) : type = WeekendBadgeType.custom;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final badgeColor = color ??
        (type == WeekendBadgeType.verified
            ? AppColors.onlineGreen
            : type == WeekendBadgeType.online
                ? AppColors.onlineGreen
                : type == WeekendBadgeType.match
                    ? AppColors.sunsetCoral
                    : type == WeekendBadgeType.spotlight
                        ? AppColors.goldenPeach
                        : theme.colorScheme.primary);

    final bgColor = backgroundColor ??
        (type == WeekendBadgeType.newMessage
            ? AppColors.sunsetCoral
            : badgeColor.withValues(alpha: 0.16));

    final borderColor = type == WeekendBadgeType.newMessage
        ? badgeColor
        : badgeColor.withValues(alpha: 0.45);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: WeekendRadius.pillRadius,
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: badgeColor),
            const SizedBox(width: 5),
          ],
          if (label != null)
            Text(
              label!,
              style: TextStyle(
                color: type == WeekendBadgeType.newMessage ? Colors.white : badgeColor,
                fontSize: fontSize,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.2,
              ),
            ),
        ],
      ),
    );
  }
}