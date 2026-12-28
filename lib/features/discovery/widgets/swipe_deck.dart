import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';

import '../../../core/theme/app_colors.dart';
import 'swipe_profile.dart';
import 'swipe_profile_card.dart';

// Re-exported for backwards compatibility: existing callers and tests
// import these types from `swipe_deck.dart` (F-007 split).
export 'swipe_profile.dart';
export 'swipe_profile_card.dart'
    show ProfileBadge, InterestChip, WeekendFilterChip, LoadingSkeleton;

/// Decides the swipe direction for a finished drag, or `null` when the drag
/// should snap back. Extracted as a pure function (F-007) so the threshold
/// and velocity rules can be unit-tested without pumping the deck.
///
/// A drag counts when it travelled at least 120dp or flung at at least
/// 700dp/s. When both are present the displacement decides, unless it is
/// negligible (20dp or less), in which case the fling direction decides.
SwipeDirection? swipeDirectionForDrag({
  required double dragDx,
  required double velocityPxPerSecond,
}) {
  const swipeThreshold = 120.0;
  const velocityThreshold = 700.0;
  if (dragDx.abs() < swipeThreshold &&
      velocityPxPerSecond.abs() < velocityThreshold) {
    return null;
  }
  final intended = dragDx.abs() > 20 ? dragDx : velocityPxPerSecond;
  return intended > 0 ? SwipeDirection.like : SwipeDirection.pass;
}

/// The swipe deck. Fills whatever bounds it is given edge-to-edge: the
/// active photograph covers the whole area, stacked previews peek from
/// behind it, and Pass / Super Like / Like float over the photo's bottom
/// edge. Horizontal pans swipe profiles; taps in the outer thirds page
/// the active profile's photographs and a centre tap opens the profile.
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

  late final AnimationController _controller;
  Animation<Offset>? _positionAnimation;

  List<SwipeProfile> _queue = [];
  Offset _dragOffset = Offset.zero;

  /// Which photograph of the active profile is showing. Owned here (not in
  /// the card) so tap zones can page photos without the pan gesture that
  /// swipes profiles ever seeing those taps; reset whenever the active
  /// profile changes.
  int _photoIndex = 0;

  /// True from the moment a swipe action starts until the card has either
  /// left the deck (success) or settled back (failure). One flag only: the
  /// previous pair let the action buttons re-enable during the failure
  /// return animation while taps were still being ignored.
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
  }

  @override
  void didUpdateWidget(covariant SwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldIds = oldWidget.profiles.map((p) => p.id).toList();
    final newIds = widget.profiles.map((p) => p.id).toList();

    if (!_actionInProgress && !_sameIds(oldIds, newIds)) {
      _queue = List.of(widget.profiles);
      _error = null;
      _dragOffset = Offset.zero;
      _photoIndex = 0;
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

    // Preload the neighbouring photograph of the active profile so paging
    // is instant.
    final active = _queue.isEmpty ? null : _queue.first;
    if (active != null && active.photoUrls.length > 1) {
      final neighbour = (_photoIndex + 1).clamp(0, active.photoUrls.length - 1);
      precacheImage(
        CachedNetworkImageProvider(active.photoUrls[neighbour]),
        context,
      );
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
    if (_actionInProgress) return;

    setState(() {
      _dragOffset += details.delta;
      _error = null;
    });
  }

  /// Tap-to-page: the outer thirds page the active profile's photographs,
  /// the centre opens the full profile. Delivered via `onTapUp`, so it only
  /// fires when the gesture arena decides this was a tap - a pan that pages
  /// photos can never also swipe the profile, and vice versa.
  void _onTapUp(TapUpDetails details, double width) {
    if (_actionInProgress) return;
    final profile = _active;
    if (profile == null) return;

    if (profile.photoUrls.length > 1 && width > 0) {
      final fraction = details.localPosition.dx / width;
      if (fraction < 0.3) {
        setState(() {
          _photoIndex = (_photoIndex - 1).clamp(
            0,
            profile.photoUrls.length - 1,
          );
        });
        return;
      }
      if (fraction > 0.7) {
        setState(() {
          _photoIndex = (_photoIndex + 1).clamp(
            0,
            profile.photoUrls.length - 1,
          );
        });
        return;
      }
    }

    widget.onProfileTap?.call(profile);
  }

  void _onPanEnd(DragEndDetails details) {
    if (_actionInProgress || _active == null) return;

    final direction = swipeDirectionForDrag(
      dragDx: _dragOffset.dx,
      velocityPxPerSecond: details.velocity.pixelsPerSecond.dx,
    );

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
    if (profile == null || _actionInProgress) return;

    _actionInProgress = true;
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
        _photoIndex = 0;
        _positionAnimation = null;
        _error = null;
        _actionInProgress = false;
      });

      if (_queue.isEmpty) {
        widget.onEmpty?.call();
      }
    } else {
      setState(() {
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

  @override
  void dispose() {
    _controller
      ..removeListener(_handleAnimation)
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

    // Full-bleed: the deck occupies every pixel it is given, and the
    // action buttons float over the photograph near its bottom edge
    // instead of taking layout space below it. The active card reserves
    // [actionSpace] at its bottom so its info overlay clears the buttons.
    const actionSpace = 104.0;
    return LayoutBuilder(
      builder: (context, constraints) {
        final topPadding = MediaQuery.paddingOf(context).top;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Stacked previews peek out from behind the active photo via a
            // slight scale/offset only - no inset, no card margin.
            if (_queue.length > 2)
              Positioned.fill(
                child: Transform.translate(
                  offset: const Offset(0, 18),
                  child: Transform.scale(
                    scale: 0.94,
                    child: RepaintBoundary(
                      child: SwipeProfileCard(
                        profile: _queue[2],
                        onTap: null,
                        bottomInset: actionSpace,
                      ),
                    ),
                  ),
                ),
              ),
            if (_queue.length > 1)
              Positioned.fill(
                child: Transform.translate(
                  offset: const Offset(0, 10),
                  child: Transform.scale(
                    scale: 0.97,
                    child: RepaintBoundary(
                      child: SwipeProfileCard(
                        profile: _queue[1],
                        onTap: null,
                        bottomInset: actionSpace,
                      ),
                    ),
                  ),
                ),
              ),

            Positioned.fill(
              child: GestureDetector(
                onPanUpdate: _onPanUpdate,
                onPanEnd: _onPanEnd,
                onTapUp: (details) => _onTapUp(details, constraints.maxWidth),
                child: Transform.translate(
                  offset: _dragOffset,
                  child: Transform.rotate(
                    angle:
                        (_dragOffset.dx / math.max(constraints.maxWidth, 1)) *
                        0.32,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: SwipeProfileCard(
                            profile: _active!,
                            onTap: null,
                            photoIndex: _photoIndex,
                            bottomInset: actionSpace,
                          ),
                        ),

                        if (_dragOffset.dx.abs() > 8)
                          Positioned(
                            top: topPadding + 64,
                            left: _dragOffset.dx > 0 ? 24 : null,
                            right: _dragOffset.dx < 0 ? 24 : null,
                            child: Opacity(
                              opacity: (_dragOffset.dx.abs() / _swipeThreshold)
                                  .clamp(0.0, 1.0),
                              child: Transform.rotate(
                                angle: _dragOffset.dx > 0 ? -0.15 : 0.15,
                                child: _SwipeLabel(
                                  label: _dragOffset.dx > 0 ? 'LIKE' : 'NOPE',
                                  color: _dragOffset.dx > 0
                                      ? AppColors.onlineGreen
                                      : AppColors.errorRed,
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

            // Floating actions over the photograph, near its bottom edge.
            // They live outside the dragged transform so they stay put (and
            // stay tappable) while the card moves, and share the deck's
            // single in-progress flag so repeated taps cannot double-fire.
            Positioned(
              left: 0,
              right: 0,
              bottom: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _ActionButton(
                        icon: Icons.close_rounded,
                        color: Theme.of(context).colorScheme.error,
                        size: 60,
                        onPressed: _actionInProgress
                            ? null
                            : () => _performAction(SwipeDirection.pass),
                      ),
                      const SizedBox(width: 20),
                      _ActionButton(
                        icon: Icons.star_rounded,
                        color: Theme.of(context).colorScheme.primary,
                        size: 52,
                        onPressed: _actionInProgress
                            ? null
                            : () => _performAction(SwipeDirection.superLike),
                      ),
                      const SizedBox(width: 20),
                      _ActionButton(
                        icon: Icons.favorite_rounded,
                        color: Colors.white,
                        backgroundColor: AppColors.sunsetCoral,
                        size: 72,
                        onPressed: _actionInProgress
                            ? null
                            : () => _performAction(SwipeDirection.like),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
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
    this.backgroundColor,
  });

  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback? onPressed;

  /// Filled treatment (Like): brand-coloured disc with a white icon, so it
  /// reads as the primary action against Pass's plain surface disc.
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: icon == Icons.close_rounded
          ? 'Pass profile'
          : (icon == Icons.star_rounded
                ? 'Super like profile'
                : 'Like profile'),
      child: SizedBox(
        width: size,
        height: size,
        child: Material(
          color: backgroundColor ?? Theme.of(context).colorScheme.surface,
          shape: const CircleBorder(),
          elevation: 6,
          shadowColor: Colors.black.withValues(alpha: 0.35),
          child: InkWell(
            borderRadius: BorderRadius.circular(size / 2),
            onTap: onPressed,
            child: Center(
              child: Opacity(
                opacity: enabled ? 1 : 0.45,
                child: Icon(icon, color: color, size: size * 0.48),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
