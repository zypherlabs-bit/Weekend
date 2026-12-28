import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../theme/app_theme.dart';
import '../../../core/theme/app_colors.dart';
import 'swipe_profile.dart';

/// Verification / presence badge shown on the discovery card.
class ProfileBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  const ProfileBadge({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(WeekendRadius.pill),
        border: Border.all(color: color.withValues(alpha: 0.45), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Interest chip shown on the discovery card.
class InterestChip extends StatelessWidget {
  final String label;
  const InterestChip({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(WeekendRadius.pill),
        border: Border.all(
          color: theme.colorScheme.primary.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Filter chip used by Explore and the filter sheets.
class WeekendFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  const WeekendFilterChip({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(WeekendRadius.pill),
          onTap: onTap,
          child: AnimatedContainer(
            duration: WeekendMotion.quick,
            curve: WeekendMotion.curve,
            constraints: onTap != null
                ? const BoxConstraints(minHeight: 48)
                : null,
            alignment: onTap != null ? Alignment.center : null,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: BoxDecoration(
              color: selected
                  ? theme.colorScheme.primary.withValues(alpha: 0.16)
                  : (theme.brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.white.withValues(alpha: 0.68)),
              borderRadius: BorderRadius.circular(WeekendRadius.pill),
              border: Border.all(
                color: selected
                    ? theme.colorScheme.primary.withValues(alpha: 0.55)
                    : theme.colorScheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected
                    ? theme.colorScheme.primary
                    : theme.colorScheme.onSurfaceVariant,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Loading skeleton shown while a discovery card's content resolves.
class LoadingSkeleton extends StatelessWidget {
  final double height;
  final double width;
  const LoadingSkeleton({
    super.key,
    this.height = 14,
    this.width = double.infinity,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: height,
      width: width,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(WeekendRadius.sm),
      ),
    );
  }
}

/// Edge-to-edge profile surface rendered by the swipe deck and its stacked
/// previews.
///
/// The photograph fills the entire area the deck is given (the full screen
/// between the status bar and the bottom navigation in the app) with
/// `BoxFit.cover`; there is deliberately no rounded-card inset and no
/// surrounding margin. Profile information is overlaid directly on the
/// photo over a bottom gradient scrim.
///
/// [photoIndex] selects which of [SwipeProfile.photoUrls] is shown; the
/// deck owns paging (tap zones) and passes the current index so the
/// segment indicator and `i / n` counter stay truthful. [bottomInset]
/// reserves the height of the deck's floating action buttons so the info
/// block never sits underneath them.
class SwipeProfileCard extends StatelessWidget {
  const SwipeProfileCard({
    super.key,
    required this.profile,
    required this.onTap,
    this.photoIndex = 0,
    this.bottomInset = 0,
  });

  final SwipeProfile profile;
  final VoidCallback? onTap;
  final int photoIndex;

  /// Extra bottom space reserved for controls floating over the photo.
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final photos = profile.photoUrls;
    final hasMultiplePhotos = photos.length > 1;
    final safePhotoIndex = photos.isEmpty
        ? 0
        : photoIndex.clamp(0, photos.length - 1);
    final imageUrl = photos.isEmpty ? null : photos[safePhotoIndex];
    final ageDisplay = profile.age > 0 ? profile.age : null;
    final topInset = MediaQuery.paddingOf(context).top;

    return Semantics(
      container: true,
      label:
          '${profile.name}${ageDisplay != null ? ', $ageDisplay' : ''}'
          '${hasMultiplePhotos ? ', photo ${safePhotoIndex + 1} of ${photos.length}' : ''}'
          '${profile.isPhotoVerified ? ', photo verified' : ''}',
      child: Material(
        color: Colors.transparent,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Decode at the rendered size (capped) instead of the
              // original: sharp on every density, bounded memory.
              final dpr = MediaQuery.devicePixelRatioOf(context);
              final memCacheWidth = constraints.maxWidth.isFinite
                  ? (constraints.maxWidth * dpr).clamp(320, 1440).round()
                  : 1080;
              // Short viewports (small phones, landscape) get a compact
              // info block so name, bio and chips still fit above the
              // floating action buttons without covering the face.
              final compact =
                  constraints.maxHeight.isFinite && constraints.maxHeight < 560;
              final bio = profile.subtitle?.trim();

              return Stack(
                fit: StackFit.expand,
                children: [
                  if (imageUrl != null)
                    CachedNetworkImage(
                      imageUrl: imageUrl,
                      fit: BoxFit.cover,
                      // Bias the crop slightly upward so faces (usually in
                      // the upper third) are not buried under the info.
                      alignment: const Alignment(0, -0.15),
                      width: double.infinity,
                      height: double.infinity,
                      memCacheWidth: memCacheWidth,
                      fadeInDuration: const Duration(milliseconds: 150),
                      // Fully opaque: a translucent placeholder would let
                      // the stacked preview behind show through while the
                      // photo loads.
                      placeholder: (context, url) => Container(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 1,
                        ),
                        child: const Icon(Icons.image_outlined, size: 48),
                      ),
                      errorWidget: (context, url, error) => Container(
                        color: scheme.surfaceContainerHighest.withValues(
                          alpha: 1,
                        ),
                        child: const Icon(Icons.person_outline, size: 48),
                      ),
                    )
                  else
                    Container(
                      color: scheme.surfaceContainerHighest.withValues(
                        alpha: 1,
                      ),
                      child: const Icon(Icons.person_outline, size: 48),
                    ),

                  // Top scrim so the pager segments read over bright skies.
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: topInset + 56,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.black.withValues(alpha: 0.28),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Bottom gradient scrim so text reads over the photo.
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            Colors.black.withValues(alpha: 0.25),
                            Colors.black.withValues(alpha: 0.78),
                          ],
                          stops: const [0.35, 0.62, 1.0],
                        ),
                      ),
                    ),
                  ),

                  // Photo pager: segments plus an `i / n` counter. The
                  // right-hand 76dp is left clear for the discovery
                  // screen's floating filter button.
                  if (hasMultiplePhotos) ...[
                    Positioned(
                      top: topInset + 12,
                      left: 16,
                      right: 76,
                      child: Row(
                        children: [
                          for (var i = 0; i < photos.length; i++)
                            Expanded(
                              child: Container(
                                height: 3,
                                margin: EdgeInsets.only(
                                  right: i == photos.length - 1 ? 0 : 6,
                                ),
                                decoration: BoxDecoration(
                                  color: i == safePhotoIndex
                                      ? Colors.white
                                      : Colors.white.withValues(alpha: 0.38),
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: topInset + 24,
                      left: 16,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(
                            WeekendRadius.pill,
                          ),
                        ),
                        child: Text(
                          '${safePhotoIndex + 1} / ${photos.length}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],

                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: bottomInset + (compact ? 14 : 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${profile.name}${ageDisplay != null ? ', $ageDisplay' : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 23 : 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                  shadows: const [
                                    Shadow(
                                      color: Colors.black54,
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (profile.isPhotoVerified) ...[
                              const SizedBox(width: 7),
                              Semantics(
                                label: 'Photo verified',
                                child: Icon(
                                  Icons.verified_rounded,
                                  size: 20,
                                  color: AppColors.onlineGreen,
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 8),
                        // Distance + city line.
                        if (profile.distanceDisplay != null ||
                            profile.city != null) ...[
                          Row(
                            children: [
                              if (profile.distanceDisplay != null) ...[
                                Icon(
                                  Icons.location_on_rounded,
                                  size: 13,
                                  color: Colors.white.withValues(alpha: 0.85),
                                ),
                                const SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    profile.distanceDisplay!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black54,
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                              if (profile.city != null &&
                                  profile.distanceDisplay != null) ...[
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
                              if (profile.city != null) ...[
                                Flexible(
                                  child: Text(
                                    profile.city!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black54,
                                          blurRadius: 6,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        // Short bio, when the profile has one.
                        if (bio != null && bio.isNotEmpty) ...[
                          Text(
                            bio,
                            maxLines: compact ? 1 : 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 13,
                              height: 1.35,
                              shadows: const [
                                Shadow(color: Colors.black54, blurRadius: 6),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        // Relationship intent + interest chips.
                        if ((profile.relationshipIntent != null &&
                                profile.relationshipIntent!.isNotEmpty) ||
                            profile.interests.isNotEmpty) ...[
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (profile.relationshipIntent != null &&
                                  profile.relationshipIntent!.isNotEmpty)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: scheme.primary.withValues(
                                      alpha: 0.18,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      WeekendRadius.pill,
                                    ),
                                    border: Border.all(
                                      color: scheme.primary.withValues(
                                        alpha: 0.5,
                                      ),
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    profile.relationshipIntent!,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              for (final interest in profile.interests.take(
                                compact ? 3 : 4,
                              ))
                                InterestChip(label: interest),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
