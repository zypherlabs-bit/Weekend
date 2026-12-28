import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../theme/app_theme.dart';

enum SwipeDirection { like, pass, superLike }

/// A single candidate shown in the discovery deck, enriched with the display
/// fields the premium card needs.
class SwipeProfile {
  const SwipeProfile({
    required this.id,
    required this.name,
    required this.age,
    required this.photoUrls,
    this.subtitle,
    this.distanceDisplay,
    this.city,
    this.isPhotoVerified = false,
    this.relationshipIntent,
    this.interests = const [],
  });

  final String id;
  final String name;
  final int age;
  final List<String> photoUrls;
  final String? subtitle;
  /// Privacy-safe distance label from the server (e.g. "12 km away", "Nearby").
  /// Never raw coordinates.
  final String? distanceDisplay;
  final String? city;
  final bool isPhotoVerified;
  final String? relationshipIntent;
  final List<String> interests;
}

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
  const LoadingSkeleton(
      {super.key, this.height = 14, this.width = double.infinity});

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

class SwipeDeck extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.profiles,
    required this.onAction,
    this.onProfileTap,
    this.onEmpty,
  });

  final List<SwipeProfile> profiles;

  final Future<bool> Function(SwipeProfile profile, SwipeDirection direction)
      onAction;

  final ValueChanged<SwipeProfile>? onProfileTap;
  final VoidCallback? onEmpty;

  @override
  State<SwipeDeck> createState() => _SwipeDeckState();
}

class _SwipeDeckState extends State<SwipeDeck>
    with SingleTickerProviderStateMixin {
  static const double _swipeThreshold = 120;
  static const double _velocityThreshold = 700;

  late final AnimationController _controller;
  Animation<Offset>? _positionAnimation;

  List<SwipeProfile> _queue = [];
  Offset _dragOffset = Offset.zero;

  bool _busy = false;
  bool _actionInProgress = false;
  String? _error;

  SwipeProfile? get _active => _queue.isEmpty ? null : _queue.first;

  @override
  void initState() {
    super.initState();
    _queue = List.of(widget.profiles);

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(_handleAnimation);

    _controller.addStatusListener(_handleAnimationStatus);
  }

  @override
  void didUpdateWidget(covariant SwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldIds = oldWidget.profiles.map((p) => p.id).toList();
    final newIds = widget.profiles.map((p) => p.id).toList();

    if (!_busy && !_actionInProgress && !_sameIds(oldIds, newIds)) {
      _queue = List.of(widget.profiles);
      _error = null;
      _dragOffset = Offset.zero;
    }

    // Preload the next card's primary photo so the transition is instant.
    if (newIds.length > 1) {
      final next = widget.profiles.firstWhere(
        (p) => p.id == newIds[1],
        orElse: () => widget.profiles.first,
      );
      if (next.photoUrls.isNotEmpty) {
        precacheImage(
          CachedNetworkImageProvider(next.photoUrls.first),
          context,
        );
      }
    }
  }

  void _animateTo(
    Offset target, {
    Duration duration = const Duration(milliseconds: 240),
    Curve curve = Curves.easeOutCubic,
  }) {
    _controller.duration = duration;
    _positionAnimation = Tween<Offset>(
      begin: _dragOffset,
      end: target,
    ).animate(CurvedAnimation(parent: _controller, curve: curve));

    _controller.forward(from: 0);
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_busy || _actionInProgress) return;

    setState(() {
      _dragOffset += details.delta;
      _error = null;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    if (_busy || _actionInProgress || _active == null) return;

    final velocity = details.velocity.pixelsPerSecond.dx;
    final dx = _dragOffset.dx;

    SwipeDirection? direction;

    if (dx.abs() >= _swipeThreshold || velocity.abs() >= _velocityThreshold) {
      final intendedDx = dx.abs() > 20 ? dx : velocity;
      direction = intendedDx > 0 ? SwipeDirection.like : SwipeDirection.pass;
    }

    if (direction == null) {
      _animateTo(
        Offset.zero,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutBack,
      );
      return;
    }

    _performAction(direction);
  }

  Future<void> _performAction(SwipeDirection direction) async {
    final profile = _active;
    if (profile == null || _busy || _actionInProgress) return;

    _actionInProgress = true;
    _busy = true;
    _error = null;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final target = Offset(
      (direction == SwipeDirection.like ||
              direction == SwipeDirection.superLike)
          ? screenWidth * 1.5
          : -screenWidth * 1.5,
      _dragOffset.dy + 60,
    );

    _animateTo(target);
    await _controller.forward(from: 0);

    bool succeeded = false;

    try {
      succeeded = await widget.onAction(profile, direction);
    } catch (_) {
      succeeded = false;
    }

    if (!mounted) return;

    if (succeeded) {
      setState(() {
        if (_queue.isNotEmpty && _queue.first.id == profile.id) {
          _queue.removeAt(0);
        }

        _dragOffset = Offset.zero;
        _positionAnimation = null;
        _error = null;
        _busy = false;
        _actionInProgress = false;
      });

      if (_queue.isEmpty) {
        widget.onEmpty?.call();
      }
    } else {
      setState(() {
        _busy = false;
        _error = 'Could not save your action. Please try again.';
      });

      _animateTo(
        Offset.zero,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutBack,
      );
      await _controller.forward(from: 0);

      if (mounted) {
        setState(() {
          _positionAnimation = null;
          _actionInProgress = false;
        });
      }
    }
  }

  bool _sameIds(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  void _handleAnimation() {
    final animation = _positionAnimation;
    if (mounted && animation != null) {
      setState(() {
        _dragOffset = animation.value;
      });
    }
  }

  void _handleAnimationStatus(AnimationStatus status) {
    // The swipe transaction is completed in _performAction.
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_handleAnimation)
      ..removeStatusListener(_handleAnimationStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_queue.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.explore_outlined, size: 56),
            const SizedBox(height: 12),
            const Text(
              'That’s everyone for now',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            const Text('Check back later for more profiles.'),
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  if (_queue.length > 2)
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: 20,
                          left: 16,
                          right: 16,
                          bottom: 0,
                        ),
                        child: Transform.scale(
                          scale: 0.9,
                          child: _ProfileCard(profile: _queue[2], onTap: null),
                        ),
                      ),
                    ),
                  if (_queue.length > 1)
                    Positioned.fill(
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: 10,
                          left: 8,
                          right: 8,
                          bottom: 0,
                        ),
                        child: Transform.scale(
                          scale: 0.95,
                          child: _ProfileCard(profile: _queue[1], onTap: null),
                        ),
                      ),
                    ),

                  Positioned.fill(
                    child: GestureDetector(
                      onPanUpdate: _onPanUpdate,
                      onPanEnd: _onPanEnd,
                      onTap: () => widget.onProfileTap?.call(_active!),
                      child: Transform.translate(
                        offset: _dragOffset,
                        child: Transform.rotate(
                          angle:
                              (_dragOffset.dx /
                                      math.max(constraints.maxWidth, 1)) *
                                  0.32,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: _ProfileCard(
                                  profile: _active!,
                                  onTap: null,
                                ),
                              ),

                              if (_dragOffset.dx.abs() > 8)
                                Positioned(
                                  top: 36,
                                  left: _dragOffset.dx > 0 ? 24 : null,
                                  right: _dragOffset.dx < 0 ? 24 : null,
                                  child: Opacity(
                                    opacity:
                                        (_dragOffset.dx.abs() / _swipeThreshold)
                                            .clamp(0.0, 1.0),
                                    child: Transform.rotate(
                                      angle: _dragOffset.dx > 0 ? -0.15 : 0.15,
                                      child: _SwipeLabel(
                                        label: _dragOffset.dx > 0
                                            ? 'LIKE'
                                            : 'NOPE',
                                        color: _dragOffset.dx > 0
                                            ? AppTheme.onlineGreen
                                            : AppTheme.errorRed,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),

        if (_error != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
              textAlign: TextAlign.center,
            ),
          ),

        const SizedBox(height: 12),

        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _ActionButton(
              icon: Icons.close_rounded,
              color: Theme.of(context).colorScheme.error,
              size: 60,
              onPressed: _busy
                  ? null
                  : () => _performAction(SwipeDirection.pass),
            ),
            const SizedBox(width: 20),
            _ActionButton(
              icon: Icons.star_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 52,
              onPressed: _busy
                  ? null
                  : () => _performAction(SwipeDirection.superLike),
            ),
            const SizedBox(width: 20),
            _ActionButton(
              icon: Icons.favorite_rounded,
              color: AppTheme.sunsetCoral,
              size: 72,
              onPressed: _busy
                  ? null
                  : () => _performAction(SwipeDirection.like),
            ),
          ],
        ),

        const SizedBox(height: 12),
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.onTap});

  final SwipeProfile profile;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final imageUrl = profile.photoUrls.isEmpty ? null : profile.photoUrls.first;
    final hasMultiplePhotos = profile.photoUrls.length > 1;
    final ageDisplay = profile.age > 0 ? profile.age : null;

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(WeekendRadius.xl),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          fit: StackFit.expand,
          children: [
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
                      Colors.black.withValues(alpha: 0.75),
                    ],
                    stops: const [0.35, 0.62, 1.0],
                  ),
                ),
              ),
            ),

            // Top-left: verification badge.
            if (profile.isPhotoVerified)
              Positioned(
                top: 16,
                left: 16,
                child: ProfileBadge(
                  icon: Icons.verified_rounded,
                  label: 'Verified',
                  color: AppTheme.onlineGreen,
                ),
              ),

            // Top-right: photo indicator (i/n) when multiple photos.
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
                    borderRadius: BorderRadius.circular(WeekendRadius.pill),
                  ),
                  child: Text(
                    '${1} / ${profile.photoUrls.length}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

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
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                  ],
                  // Relationship intent chip.
                  if (profile.relationshipIntent != null &&
                      profile.relationshipIntent!.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(WeekendRadius.pill),
                        border: Border.all(
                          color: scheme.primary.withValues(alpha: 0.5),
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
                    const SizedBox(height: 8),
                  ],
                  // Interest chips.
                  if (profile.interests.isNotEmpty) ...[
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: profile.interests
                          .take(4)
                          .map(
                            (interest) => InterestChip(label: interest),
                          )
                          .toList(),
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
}

class _SwipeLabel extends StatelessWidget {
  const _SwipeLabel({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: 3),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 28,
          fontWeight: FontWeight.w900,
          letterSpacing: 2,
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.icon,
    required this.color,
    required this.size,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: icon == Icons.close_rounded
          ? 'Pass profile'
          : (icon == Icons.star_rounded
                ? 'Super like profile'
                : 'Like profile'),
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
              child: Icon(
                icon,
                color: color,
                size: size * 0.48,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
