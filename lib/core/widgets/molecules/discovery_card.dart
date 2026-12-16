import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../models/models.dart';
import '../atoms/weekend_badge.dart';
import '../atoms/weekend_chip.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';

/// Discovery profile card with photo, details, and like/pass actions.
class DiscoveryCard extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback? onLike;
  final VoidCallback? onPass;
  final VoidCallback? onSuperLike;
  final VoidCallback? onTap;
  final bool showActions;
  final int photoIndex;
  final int photoCount;
  final VoidCallback? onPhotoPageChanged;

  const DiscoveryCard({
    super.key,
    required this.profile,
    this.onLike,
    this.onPass,
    this.onSuperLike,
    this.onTap,
    this.showActions = true,
    this.photoIndex = 0,
    this.photoCount = 1,
    this.onPhotoPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final imageUrl = profile.photos.isNotEmpty
        ? profile.photos[photoIndex]
        : null;
    final hasMultiplePhotos = profile.photos.length > 1;
    final ageDisplay = profile.age > 0 ? profile.age : null;

    return Material(
      color: Colors.transparent,
      borderRadius: WeekendRadius.xlRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Background image
            if (imageUrl != null)
              CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                placeholder: (context, url) => Container(
                  color: scheme.surfaceContainerHighest,
                  child: const Icon(Icons.image_outlined, size: 48),
                ),
                errorWidget: (context, url, error) => Container(
                  color: scheme.surfaceContainerHighest,
                  child: const Icon(Icons.person_outline, size: 48),
                ),
              )
            else
              Container(
                color: scheme.surfaceContainerHighest,
                child: const Icon(Icons.person_outline, size: 48),
              ),

            // Bottom gradient scrim
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withValues(alpha: 0.25),
                      Colors.black.withValues(alpha: 0.75),
                    ],
                    stops: const [0.35, 0.62, 1.0],
                  ),
                ),
              ),
            ),

            // Top-left: verification badge
            if (profile.isPhotoVerified)
              Positioned(top: 16, left: 16, child: WeekendBadge.verified()),

            // Top-right: photo indicator
            if (hasMultiplePhotos)
              Positioned(
                top: 16,
                right: 16,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.45),
                    borderRadius: WeekendRadius.pillRadius,
                  ),
                  child: Text(
                    '${photoIndex + 1} / $photoCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

            // Bottom content
            Positioned(
              left: 20,
              right: 20,
              bottom: 22,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${profile.name}${ageDisplay != null ? ', $ageDisplay' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      if (profile.isSpotlit) WeekendBadge.spotlight(),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Distance + city line
                  if (profile.distanceDisplay.isNotEmpty ||
                      profile.city.isNotEmpty) ...[
                    Row(
                      children: [
                        if (profile.distanceDisplay.isNotEmpty) ...[
                          Icon(
                            Icons.location_on_rounded,
                            size: 13,
                            color: Colors.white.withValues(alpha: 0.85),
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              profile.distanceDisplay,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                        if (profile.city.isNotEmpty &&
                            profile.distanceDisplay.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            '·',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.5),
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(width: 6),
                        ],
                        if (profile.city.isNotEmpty) ...[
                          Flexible(
                            child: Text(
                              profile.city,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Relationship intent chip
                  if (profile.relationshipIntent.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.18),
                        borderRadius: WeekendRadius.pillRadius,
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.5),
                          width: 1,
                        ),
                      ),
                      child: Text(
                        profile.relationshipIntent,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Interest chips
                  if (profile.interests.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: profile.interests
                          .take(4)
                          .map(
                            (interest) => WeekendChip(
                              label: interest,
                              icon: _interestIcon(interest),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                  // Actions
                  if (showActions) ...[
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _ActionButton(
                          icon: Icons.close_rounded,
                          color: AppColors.errorRed,
                          size: 56,
                          onPressed: onPass,
                          semanticsLabel: 'Pass',
                        ),
                        const SizedBox(width: 16),
                        _ActionButton(
                          icon: Icons.star_rounded,
                          color: scheme.primary,
                          size: 48,
                          onPressed: onSuperLike,
                          semanticsLabel: 'Super Like',
                        ),
                        const SizedBox(width: 16),
                        _ActionButton(
                          icon: Icons.favorite_rounded,
                          color: AppColors.sunsetCoral,
                          size: 64,
                          onPressed: onLike,
                          semanticsLabel: 'Like',
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData? _interestIcon(String interest) {
    final lower = interest.toLowerCase();
    if (lower.contains('coffee') || lower.contains('cafe')) {
      return Icons.coffee_rounded;
    }
    if (lower.contains('music') || lower.contains('concert')) {
      return Icons.music_note_rounded;
    }
    if (lower.contains('travel') || lower.contains('trip')) {
      return Icons.flight_rounded;
    }
    if (lower.contains('hiking') || lower.contains('nature')) {
      return Icons.hiking_rounded;
    }
    if (lower.contains('movie') || lower.contains('film')) {
      return Icons.movie_rounded;
    }
    if (lower.contains('game') || lower.contains('gaming')) {
      return Icons.videogame_asset_rounded;
    }
    if (lower.contains('art') || lower.contains('museum')) {
      return Icons.palette_rounded;
    }
    if (lower.contains('sport') || lower.contains('fitness')) {
      return Icons.fitness_center_rounded;
    }
    if (lower.contains('food') ||
        lower.contains('cooking') ||
        lower.contains('restaurant')) {
      return Icons.restaurant_rounded;
    }
    if (lower.contains('book') || lower.contains('reading')) {
      return Icons.book_rounded;
    }
    if (lower.contains('photo')) {
      return Icons.photo_camera_rounded;
    }
    return null;
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onPressed;
  final String semanticsLabel;

  const _ActionButton({
    required this.icon,
    required this.color,
    required this.size,
    this.onPressed,
    required this.semanticsLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          shape: const CircleBorder(),
          elevation: 5,
          child: InkWell(
            borderRadius: BorderRadius.circular(size / 2),
            onTap: onPressed,
            child: Center(
              child: Icon(icon, color: color, size: size * 0.48),
            ),
          ),
        ),
      ),
    );
  }
}
