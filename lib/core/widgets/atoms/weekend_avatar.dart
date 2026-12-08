import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_radii.dart';

/// Profile avatar with fallback initials, loading/error states, and optional indicators.
class WeekendAvatar extends StatelessWidget {
  final String? imageUrl;
  final String? name;
  final double radius;
  final bool showVerificationBadge;
  final bool showOnlineIndicator;
  final bool isOnline;
  final VoidCallback? onTap;

  const WeekendAvatar({
    super.key,
    this.imageUrl,
    this.name,
    this.radius = 24,
    this.showVerificationBadge = false,
    this.showOnlineIndicator = false,
    this.isOnline = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    Widget avatar;

    if (imageUrl != null && imageUrl!.isNotEmpty) {
      avatar = ClipOval(
        child: CachedNetworkImage(
          imageUrl: imageUrl!,
          width: radius * 2,
          height: radius * 2,
          fit: BoxFit.cover,
          placeholder: (context, url) => _buildPlaceholder(theme),
          errorWidget: (context, url, error) => _buildFallback(theme),
        ),
      );
    } else {
      avatar = _buildFallback(theme);
    }

    final badges = <Widget>[];

    if (showVerificationBadge) {
      badges.add(
        Positioned(
          right: 0,
          bottom: radius * 0.3,
          child: Container(
            width: radius * 0.55,
            height: radius * 0.55,
            decoration: BoxDecoration(
              color: AppColors.onlineGreen,
              shape: BoxShape.circle,
              border: Border.all(color: theme.scaffoldBackgroundColor, width: 2),
            ),
            child: Icon(
              Icons.verified_rounded,
              size: radius * 0.3,
              color: Colors.white,
            ),
          ),
        ),
      );
    }

    if (showOnlineIndicator && isOnline) {
      badges.add(
        Positioned(
          right: showVerificationBadge ? radius * 0.5 : 0,
          bottom: showVerificationBadge ? radius * 0.7 : radius * 0.3,
          child: Container(
            width: radius * 0.45,
            height: radius * 0.45,
            decoration: BoxDecoration(
              color: AppColors.onlineGreen,
              shape: BoxShape.circle,
              border: Border.all(color: theme.scaffoldBackgroundColor, width: 2),
            ),
          ),
        ),
      );
    }

    final child = Stack(
      clipBehavior: Clip.none,
      children: [
        avatar,
        ...badges,
      ],
    );

    if (onTap == null) return child;

    return GestureDetector(
      onTap: onTap,
      child: child,
    );
  }

  Widget _buildPlaceholder(ThemeData theme) => Container(
        width: radius * 2,
        height: radius * 2,
        color: theme.colorScheme.surfaceContainerHighest,
        child: const Icon(Icons.person_outline, size: 24),
      );

  Widget _buildFallback(ThemeData theme) {
    final initials = _getInitials(name);
    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [AppColors.sunsetCoral, AppColors.violetDeep],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        initials,
        style: TextStyle(
          color: Colors.white,
          fontSize: radius * 0.6,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  String _getInitials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    final parts = name.trim().split(' ');
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }
}