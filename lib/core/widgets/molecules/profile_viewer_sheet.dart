import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../models/models.dart';
import '../atoms/weekend_badge.dart';
import '../atoms/weekend_chip.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_radii.dart';

/// Full-screen profile viewer sheet with photo gallery, prompts, and actions.
class ProfileViewerSheet extends StatefulWidget {
  final UserProfile profile;
  final int initialIndex;
  final VoidCallback? onLike;
  final VoidCallback? onPass;
  final VoidCallback? onReport;
  final VoidCallback? onBlock;
  final VoidCallback? onShare;

  const ProfileViewerSheet({
    super.key,
    required this.profile,
    this.initialIndex = 0,
    this.onLike,
    this.onPass,
    this.onReport,
    this.onBlock,
    this.onShare,
  });

  @override
  State<ProfileViewerSheet> createState() => _ProfileViewerSheetState();
}

class _ProfileViewerSheetState extends State<ProfileViewerSheet> {
  late PageController _pageController;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    final photoCount = widget.profile.photos.length;
    _currentIndex = photoCount == 0
        ? 0
        : widget.initialIndex.clamp(0, photoCount - 1);
    _pageController = PageController(initialPage: _currentIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final photos = widget.profile.photos;
    final hasPhotos = photos.isNotEmpty;

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                width: 42,
                height: 4,
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.28),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),

              // Photo gallery
              if (hasPhotos)
                SizedBox(
                  height: MediaQuery.of(context).size.height * 0.45,
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _pageController,
                        itemCount: photos.length,
                        onPageChanged: (index) =>
                            setState(() => _currentIndex = index),
                        itemBuilder: (context, index) {
                          final url = photos[index];
                          return CachedNetworkImage(
                            imageUrl: url,
                            fit: BoxFit.cover,
                            width: double.infinity,
                            height: double.infinity,
                            placeholder: (context, url) => Container(
                              color: scheme.surfaceContainerHighest,
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            errorWidget: (context, url, error) => Container(
                              color: scheme.surfaceContainerHighest,
                              child: const Icon(Icons.person_outline, size: 64),
                            ),
                          );
                        },
                      ),
                      // Photo indicator
                      if (photos.length > 1)
                        Positioned(
                          bottom: 12,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.5),
                                borderRadius: WeekendRadius.pillRadius,
                              ),
                              child: Text(
                                '${_currentIndex + 1} / ${photos.length}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // Profile details
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                  children: [
                    _buildHeader(theme, scheme),
                    if (widget.profile.bio.isNotEmpty)
                      _buildSection('About', widget.profile.bio, theme),
                    if (widget.profile.interests.isNotEmpty)
                      _buildInterests(theme),
                    if (widget.profile.prompts.isNotEmpty) _buildPrompts(theme),
                    _buildAboutThem(theme),
                    _buildTrustSection(theme),
                    const SizedBox(height: 24),
                    _buildActionButtons(theme, scheme),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader(ThemeData theme, ColorScheme scheme) {
    final ageDisplay = widget.profile.age > 0 ? widget.profile.age : null;

    return Column(
      children: [
        // No second copy of the current photo here: the PageView gallery
        // above already shows it full-bleed (the duplicate 140dp banner
        // repeated the same image directly under the fold).
        Row(
          children: [
            Expanded(
              child: Text(
                widget.profile.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (ageDisplay != null) ...[
              const SizedBox(width: 8),
              Text(
                '$ageDisplay',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (widget.profile.isPhotoVerified) ...[
              const SizedBox(width: 8),
              WeekendBadge.verified(),
            ],
          ],
        ),
        if (widget.profile.city.isNotEmpty ||
            widget.profile.distanceDisplay.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            [
              if (widget.profile.city.isNotEmpty) widget.profile.city,
              if (widget.profile.distanceDisplay.isNotEmpty)
                widget.profile.distanceDisplay,
            ].join('  ·  '),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
        ],
      ],
    );
  }

  Widget _buildSection(String title, String content, ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            content,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInterests(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Interests',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: widget.profile.interests
                .map(
                  (interest) => WeekendChip(
                    label: interest,
                    icon: _interestIcon(interest),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildPrompts(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Prompts',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: widget.profile.prompts.map((prompt) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DetailRow(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: prompt.questionText,
                  value: prompt.answer,
                  theme: theme,
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAboutThem(ThemeData theme) {
    final profile = widget.profile;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'About them',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          if (profile.occupation.isNotEmpty)
            _DetailRow(
              icon: Icons.work_rounded,
              label: 'Occupation',
              value: profile.occupation,
              theme: theme,
            ),
          if (profile.education.isNotEmpty)
            _DetailRow(
              icon: Icons.school_rounded,
              label: 'Education',
              value: profile.education,
              theme: theme,
            ),
          if (profile.heightCm != null)
            _DetailRow(
              icon: Icons.height_rounded,
              label: 'Height',
              value: '${profile.heightCm} cm',
              theme: theme,
            ),
          if (profile.languages.isNotEmpty)
            _DetailRow(
              icon: Icons.translate_rounded,
              label: 'Languages',
              value: profile.languages.join(', '),
              theme: theme,
            ),
          if (profile.smoking != null)
            _DetailRow(
              icon: Icons.smoke_free_rounded,
              label: 'Smoking',
              value: profile.smoking!,
              theme: theme,
            ),
          if (profile.drinking != null)
            _DetailRow(
              icon: Icons.wine_bar_rounded,
              label: 'Drinking',
              value: profile.drinking!,
              theme: theme,
            ),
          if (profile.exercise != null)
            _DetailRow(
              icon: Icons.fitness_center_rounded,
              label: 'Exercise',
              value: profile.exercise!,
              theme: theme,
            ),
          if (profile.pets != null)
            _DetailRow(
              icon: Icons.pets_rounded,
              label: 'Pets',
              value: profile.pets!,
              theme: theme,
            ),
          if (profile.children != null)
            _DetailRow(
              icon: Icons.child_care_rounded,
              label: 'Children',
              value: profile.children!,
              theme: theme,
            ),
        ],
      ),
    );
  }

  Widget _buildTrustSection(ThemeData theme) {
    final profile = widget.profile;
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Trust',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _DetailRow(
                  icon: Icons.shield_rounded,
                  label: 'Verification',
                  value: profile.isPhotoVerified
                      ? 'Photo verified'
                      : 'Not photo verified',
                  theme: theme,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _DetailRow(
                  icon: Icons.trending_up_rounded,
                  label: 'Trust score',
                  value: '${profile.trustScore}%',
                  theme: theme,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(ThemeData theme, ColorScheme scheme) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: widget.onPass,
            icon: const Icon(Icons.close_rounded),
            label: const Text('Pass'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.errorRed,
              side: BorderSide(color: AppColors.errorRed),
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: WeekendRadius.mdRadius,
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            onPressed: widget.onLike,
            icon: const Icon(Icons.favorite_rounded),
            label: const Text('Like'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.sunsetCoral,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: WeekendRadius.mdRadius,
              ),
            ),
          ),
        ),
      ],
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

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final ThemeData theme;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: theme.colorScheme.onSurfaceVariant.withValues(
                      alpha: 0.7,
                    ),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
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
