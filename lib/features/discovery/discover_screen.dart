import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../providers/feature_providers.dart';
import 'widgets/swipe_deck.dart';
import '../../providers/weekend_provider.dart'
    show weekendProvider, WeekendState;
import '../../repositories/discovery_repository.dart';
import '../../services/ad_service.dart';
import '../../repositories/ad_repository.dart';
import '../../core/widgets/atoms/weekend_tag.dart';
import '../../core/widgets/molecules/weekend_section.dart';
import '../../widgets/match_celebration_dialog.dart';
import '../../widgets/weekend_states.dart';
import '../../core/theme/app_motion.dart';
import '../../core/theme/app_radii.dart';
import '../../core/theme/app_spacing.dart';
import '../../widgets/weekend_design_system.dart';
import '../../core/widgets/organisms/weekend_bottom_sheet.dart';
import '../../core/widgets/atoms/weekend_badge.dart';

class DiscoverScreen extends ConsumerStatefulWidget {
  const DiscoverScreen({super.key});
  @override
  ConsumerState<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends ConsumerState<DiscoverScreen>
    with WidgetsBindingObserver, AutomaticKeepAliveClientMixin {
  final AdService _adService = AdService(repository: AdRepository());
  final Set<String> _impressionSubmitted = {};

  bool _celebrationListenerRegistered = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _adService.startActiveDiscoveryTimer();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _adService.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.inactive:
        _adService.pauseTimer();
        break;
      case AppLifecycleState.resumed:
        _adService.resumeTimer();
        break;
      default:
        break;
    }
  }

  void _recordSeenImpression(UserProfile topCard) {
    final photoId = topCard.primaryPhotoId;
    if (photoId.isEmpty || _impressionSubmitted.contains(photoId)) return;
    _impressionSubmitted.add(photoId);
    unawaited(DiscoveryRepository().recordPhotoImpressions([photoId]));
  }

  void _showMatchCelebration(UserProfile matchedUser) {
    showDialog<UserProfile>(
      context: context,
      barrierDismissible: false,
      builder: (context) => MatchCelebrationDialog(
        currentUser: ref.read(weekendProvider).currentUser,
        matchedUser: matchedUser,
        onStartChat: () {
          Navigator.pop(context);
          ref.read(weekendProvider.notifier).clearCelebration();
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                "It's a match! Open the Chat tab to start messaging.",
              ),
            ),
          );
        },
        onDismiss: () {
          Navigator.pop(context);
          ref.read(weekendProvider.notifier).clearCelebration();
        },
      ),
    );
  }

  void _openProfile(UserProfile profile) {
    WeekendBottomSheet.show(
      context: context,
      title: profile.name,
      builder: (context) => _ProfileDetailSheet(profile: profile),
    );
  }

  void _showFilterSheet() {
    WeekendBottomSheet.show(
      context: context,
      title: 'Discovery Filters',
      builder: (context) => const _DiscoveryFilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final state = ref.watch(weekendProvider);
    final surge = ref.watch(surgeProvider);

    if (!_celebrationListenerRegistered) {
      ref.listen<WeekendState>(weekendProvider, (previous, next) {
        if (previous?.recentMatchCelebration == null &&
            next.recentMatchCelebration != null &&
            mounted) {
          _showMatchCelebration(next.recentMatchCelebration!);
        }
      });
      _celebrationListenerRegistered = true;
    }

    final profiles = state.deckProfiles;
    final topProfile = profiles.isEmpty ? null : profiles.last;

    if (topProfile != null) {
      _recordSeenImpression(topProfile);
    }

    if (topProfile == null) {
      return _EmptyDiscovery(
        onAdjustFilters: _showFilterSheet,
        onRediscover: () =>
            ref.read(weekendProvider.notifier).loadDiscoveryProfiles(),
        onExplore: () => context.push('/explore'),
        onWeekendPlans: () => context.push('/plans'),
        isLoading: state.isLoadingDiscovery,
        errorMessage: state.discoveryError,
      );
    }

    // Immersive full-bleed layout: the deck (and its photograph) fills the
    // entire area between the status bar and the bottom navigation. The
    // old mode-tab row and header are gone - no layout space is spent on
    // chrome. Discovery modes, radius, Explore and Weekend Plans live in
    // the filter sheet behind the single floating tune button, and a live
    // surge is a small pill over the photo's top-left corner.
    final topPadding = MediaQuery.paddingOf(context).top;

    return Stack(
      fit: StackFit.expand,
      children: [
        SwipeDeck(
          profiles: profiles.reversed.map((profile) {
            return SwipeProfile(
              id: profile.id,
              name: profile.name,
              age: profile.age,
              photoUrls: profile.photos,
              subtitle: profile.bio.isEmpty ? null : profile.bio,
              distanceDisplay: profile.distanceDisplay.isNotEmpty
                  ? profile.distanceDisplay
                  : null,
              city: profile.city.isNotEmpty ? profile.city : null,
              isPhotoVerified: profile.isPhotoVerified,
              relationshipIntent: profile.relationshipIntent.isNotEmpty
                  ? profile.relationshipIntent
                  : null,
              interests: profile.commonInterests.isNotEmpty
                  ? profile.commonInterests
                  : profile.interests,
            );
          }).toList(),
          onAction: (SwipeProfile profile, SwipeDirection direction) async {
            final notifier = ref.read(weekendProvider.notifier);
            try {
              if (direction == SwipeDirection.pass) {
                await notifier.swipeLeft(profile.id);
              } else {
                final current = ref.read(weekendProvider);
                final userProfile = current.deckProfiles.firstWhere(
                  (candidate) => candidate.id == profile.id,
                  orElse: () => throw StateError('profile not in deck'),
                );
                await notifier.swipeRight(
                  userProfile,
                  isStandOut: direction == SwipeDirection.superLike,
                );
              }

              final stillPresent = ref
                  .read(weekendProvider)
                  .deckProfiles
                  .any((candidate) => candidate.id == profile.id);
              return !stillPresent;
            } catch (_) {
              return false;
            }
          },
          onProfileTap: (SwipeProfile profile) {
            final current = ref.read(weekendProvider);
            final userProfile = current.deckProfiles.firstWhere(
              (candidate) => candidate.id == profile.id,
              orElse: () => throw StateError('profile not in deck'),
            );
            if (mounted) {
              _openProfile(userProfile);
            }
          },
          onEmpty: () =>
              ref.read(weekendProvider.notifier).loadDiscoveryProfiles(),
        ),
        Positioned(
          top: topPadding + 8,
          right: 16,
          child: WeekendGlassIconButton(
            icon: Icons.tune_rounded,
            semanticLabel: 'Discovery filters',
            onPressed: _showFilterSheet,
          ),
        ),
        if (surge.active)
          Positioned(
            top: topPadding + 8,
            left: 16,
            child: Semantics(
              label: 'Swipe surge is active in ${surge.city}',
              child: WeekendGlass.subtle(
                padding: const EdgeInsets.symmetric(
                  horizontal: WeekendSpacing.md,
                  vertical: WeekendSpacing.sm,
                ),
                radius: WeekendRadius.md,
                child: Text(
                  'Swipe surge active',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ModeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      // Own transparent Material so the InkWell does not depend on an
      // ancestor Scaffold (same pattern as WeekendChip).
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: WeekendRadius.pillRadius,
          child: AnimatedContainer(
            duration: AppMotion.quick,
            curve: AppMotion.curve,
            constraints: const BoxConstraints(minHeight: 48),
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(
              horizontal: WeekendSpacing.lg,
              vertical: WeekendSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary
                  : (theme.brightness == Brightness.dark
                        ? Colors.white.withValues(alpha: 0.12)
                        : Colors.black.withValues(alpha: 0.08)),
              borderRadius: WeekendRadius.pillRadius,
              border: Border.all(
                color: selected
                    ? scheme.primary
                    : (theme.brightness == Brightness.dark
                          ? Colors.white.withValues(alpha: 0.3)
                          : scheme.onSurface.withValues(alpha: 0.14)),
              ),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                // Unselected tabs previously hardcoded Colors.white, which
                // was invisible on the light-theme chip fill.
                color: selected
                    ? scheme.onPrimary
                    : (theme.brightness == Brightness.dark
                          ? Colors.white
                          : scheme.onSurface),
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyDiscovery extends StatelessWidget {
  final VoidCallback onAdjustFilters;
  final VoidCallback onRediscover;

  /// Explore and Weekend Plans stay reachable from here (existing routes
  /// `/explore` and `/plans`) now that they are no longer bottom tabs and
  /// the Discover header row is gone.
  final VoidCallback? onExplore;
  final VoidCallback? onWeekendPlans;

  /// F-004/F-008: while a discovery load is in flight (or has failed with
  /// no profiles to show) this surface renders the shared loading/error
  /// states instead of claiming the deck is genuinely empty.
  final bool isLoading;
  final String? errorMessage;

  const _EmptyDiscovery({
    required this.onAdjustFilters,
    required this.onRediscover,
    this.onExplore,
    this.onWeekendPlans,
    this.isLoading = false,
    this.errorMessage,
  });

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.padding.bottom;

    return Stack(
      fit: StackFit.expand,
      children: [
        const WeekendAtmosphere(child: SizedBox.expand()),
        SafeArea(
          top: true,
          bottom: false,
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(
                    right: WeekendSpacing.md,
                    top: WeekendSpacing.sm,
                  ),
                  child: WeekendGlassIconButton(
                    icon: Icons.tune_rounded,
                    semanticLabel: 'Discovery filters',
                    onPressed: onAdjustFilters,
                  ),
                ),
              ),
              Expanded(
                child: isLoading
                    ? const WeekendLoadingState(message: 'Loading profiles…')
                    : errorMessage != null
                    ? WeekendErrorState(
                        message: errorMessage!,
                        onRetry: onRediscover,
                      )
                    : Center(
                        // Scrollable so short/landscape heights cannot
                        // overflow (Phase D regression: 138dp overflow at
                        // 640x360, 10dp at 320x560).
                        child: SingleChildScrollView(
                          child: Padding(
                            padding: EdgeInsets.all(WeekendSpacing.xxl),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 560),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.people_outline_rounded,
                                    size: 64,
                                    color: Colors.white38,
                                  ),
                                  const SizedBox(height: WeekendSpacing.lg),
                                  Text(
                                    'No profiles right now',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                        ),
                                  ),
                                  const SizedBox(height: WeekendSpacing.md),
                                  Text(
                                    'Try another discovery mode or adjust your filters.',
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.7,
                                      ),
                                      fontSize: 14,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: WeekendSpacing.xl),
                                  WeekendGlassButton(
                                    label: 'Adjust filters',
                                    onPressed: onAdjustFilters,
                                    primary: true,
                                  ),
                                  const SizedBox(height: WeekendSpacing.md),
                                  WeekendGlassButton(
                                    label: 'Rediscover',
                                    onPressed: onRediscover,
                                    primary: false,
                                  ),
                                  if (onExplore != null) ...[
                                    const SizedBox(height: WeekendSpacing.md),
                                    WeekendGlassButton(
                                      label: 'Explore',
                                      icon: Icons.explore_outlined,
                                      onPressed: onExplore,
                                      primary: false,
                                    ),
                                  ],
                                  if (onWeekendPlans != null) ...[
                                    const SizedBox(height: WeekendSpacing.md),
                                    WeekendGlassButton(
                                      label: 'Weekend Plans',
                                      icon: Icons.event_rounded,
                                      onPressed: onWeekendPlans,
                                      primary: false,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
              SizedBox(height: 80 + bottomInset),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProfileDetailSheet extends StatelessWidget {
  final UserProfile profile;
  const _ProfileDetailSheet({required this.profile});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    // Hosted by WeekendBottomSheet.show, which already provides the drag
    // handle, title and its own draggable scroll view. Nesting another
    // DraggableScrollableSheet + ListView here gave the inner sheet
    // infinite-height constraints ("BoxConstraints forces an infinite
    // height") whenever a profile was tapped open. Shrink-wrap instead
    // and let the host scroll.
    return WeekendGlass.strong(
      padding: EdgeInsets.zero,
      radius: WeekendRadius.xl,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          WeekendSpacing.lg,
          WeekendSpacing.lg,
          WeekendSpacing.lg,
          WeekendSpacing.xxl,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildProfileHeader(theme, scheme),
            if (profile.bio.trim().isNotEmpty) ...[
              WeekendSection(
                title: 'About',
                child: Text(
                  profile.bio.trim(),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                    height: 1.5,
                  ),
                ),
              ),
            ],
            if (profile.interests.isNotEmpty) ...[
              WeekendSection(
                title: 'Interests',
                child: WeekendTagGroup(
                  tags: profile.interests
                      .map((i) => WeekendTagData(label: i))
                      .toList(),
                  highlightedLabels: profile.commonInterests.toSet(),
                ),
              ),
            ],
            if (profile.prompts.isNotEmpty) ...[
              WeekendSection(
                title: 'Prompts',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final prompt in profile.prompts)
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: WeekendSpacing.md,
                        ),
                        child: WeekendDetailRow(
                          icon: Icons.chat_bubble_outline_rounded,
                          label: prompt.questionText,
                          value: prompt.answer,
                        ),
                      ),
                  ],
                ),
              ),
            ],
            WeekendSection(
              title: 'About them',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (profile.occupation.trim().isNotEmpty)
                    WeekendDetailRow(
                      icon: Icons.work_rounded,
                      label: 'Occupation',
                      value: profile.occupation,
                    ),
                  if (profile.education.trim().isNotEmpty)
                    WeekendDetailRow(
                      icon: Icons.school_rounded,
                      label: 'Education',
                      value: profile.education,
                    ),
                  if (profile.heightCm != null)
                    WeekendDetailRow(
                      icon: Icons.height_rounded,
                      label: 'Height',
                      value: '${profile.heightCm} cm',
                    ),
                  if (profile.languages.isNotEmpty)
                    WeekendDetailRow(
                      icon: Icons.translate_rounded,
                      label: 'Languages',
                      value: profile.languages.join(', '),
                    ),
                  if (profile.smoking != null)
                    WeekendDetailRow(
                      icon: Icons.smoke_free_rounded,
                      label: 'Smoking',
                      value: profile.smoking!,
                    ),
                  if (profile.drinking != null)
                    WeekendDetailRow(
                      icon: Icons.wine_bar_rounded,
                      label: 'Drinking',
                      value: profile.drinking!,
                    ),
                ],
              ),
            ),
            WeekendSection(
              title: 'Trust',
              child: Row(
                children: [
                  Expanded(
                    child: WeekendDetailRow(
                      icon: Icons.shield_rounded,
                      label: 'Verification',
                      value: profile.isPhotoVerified
                          ? 'Photo verified'
                          : 'Not photo verified',
                    ),
                  ),
                  const SizedBox(width: WeekendSpacing.lg),
                  Expanded(
                    child: WeekendDetailRow(
                      icon: Icons.trending_up_rounded,
                      label: 'Trust score',
                      value: '${profile.trustScore}%',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader(ThemeData theme, ColorScheme scheme) {
    final age = profile.age > 0 ? profile.age : null;
    final photo = profile.photos.isNotEmpty ? profile.photos.first : null;

    return Column(
      children: [
        if (photo != null) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(WeekendRadius.xl),
            child: CachedNetworkImage(
              imageUrl: photo,
              height: 140,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: WeekendSpacing.lg),
        ],
        Row(
          children: [
            Expanded(
              child: Text(
                profile.name,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (age != null) ...[
              const SizedBox(width: WeekendSpacing.md),
              Text(
                '$age',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
            if (profile.isPhotoVerified) ...[
              const SizedBox(width: WeekendSpacing.md),
              WeekendBadge.verified(),
            ],
          ],
        ),
        if (profile.city.trim().isNotEmpty ||
            profile.distanceDisplay.trim().isNotEmpty) ...[
          const SizedBox(height: WeekendSpacing.md),
          Text(
            [
              if (profile.city.trim().isNotEmpty) profile.city.trim(),
              if (profile.distanceDisplay.trim().isNotEmpty)
                profile.distanceDisplay,
            ].join('  ·  '),
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 14),
          ),
        ],
      ],
    );
  }
}

class _DiscoveryFilterSheet extends ConsumerStatefulWidget {
  const _DiscoveryFilterSheet();

  @override
  ConsumerState<_DiscoveryFilterSheet> createState() =>
      _DiscoveryFilterSheetState();
}

class _DiscoveryFilterSheetState extends ConsumerState<_DiscoveryFilterSheet> {
  late int _radius;

  @override
  void initState() {
    super.initState();
    _radius = ref.read(weekendProvider).locationPreferences.discoveryRadiusKm;
  }

  void _openRoute(String path) {
    final router = GoRouter.of(context);
    Navigator.pop(context);
    router.push(path);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedMode = ref.watch(weekendProvider).selectedMode;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: WeekendGlass.strong(
        padding: EdgeInsets.all(WeekendSpacing.xl),
        radius: WeekendRadius.xl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // No drag handle/title here: WeekendBottomSheet.show already
            // renders both (duplicating them produced a sheet-in-sheet
            // with two "Discovery Filters" headings).
            //
            // The discovery modes used to be a tab row above the deck.
            // They now live here, behind the floating tune button, so the
            // photograph keeps the whole screen; selecting a mode reloads
            // the deck exactly as the old tabs did.
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Discovery mode',
                style: theme.textTheme.titleSmall?.copyWith(
                  color: theme.colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: WeekendSpacing.md),
            Wrap(
              spacing: WeekendSpacing.sm,
              runSpacing: WeekendSpacing.sm,
              children: [
                for (final mode in DiscoveryMode.values)
                  _ModeTab(
                    label: mode.title,
                    selected: selectedMode == mode,
                    onTap: () {
                      ref
                          .read(weekendProvider.notifier)
                          .selectDiscoveryMode(mode);
                      ref
                          .read(weekendProvider.notifier)
                          .loadDiscoveryProfiles();
                    },
                  ),
              ],
            ),
            const SizedBox(height: WeekendSpacing.xl),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Discovery radius: $_radius km',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: WeekendSpacing.lg),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                thumbColor: theme.colorScheme.primary,
                activeTrackColor: theme.colorScheme.primary,
                inactiveTrackColor: theme.colorScheme.surfaceContainerHighest,
                trackHeight: 4,
              ),
              child: Slider(
                value: _radius.toDouble(),
                min: 1,
                max: 100,
                divisions: 20,
                label: '$_radius km',
                onChanged: (value) {
                  setState(() => _radius = value.round());
                  ref
                      .read(weekendProvider.notifier)
                      .setDiscoveryRadius(_radius);
                },
              ),
            ),
            const SizedBox(height: WeekendSpacing.xl),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.explore_outlined),
              title: const Text('Explore'),
              subtitle: const Text(
                'Nearby people, weekend previews and crossed paths',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openRoute('/explore'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_rounded),
              title: const Text('Weekend Plans'),
              subtitle: const Text('People and plans in your area'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => _openRoute('/plans'),
            ),
            const SizedBox(height: WeekendSpacing.xl),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: () async {
                  try {
                    await ref
                        .read(weekendProvider.notifier)
                        .saveLocationPreferences();
                    if (context.mounted) Navigator.pop(context);
                  } catch (e) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text(
                          'Filters could not be saved. Check your connection.',
                        ),
                        backgroundColor: theme.colorScheme.error,
                      ),
                    );
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: WeekendRadius.pillRadius,
                  ),
                ),
                child: const Text(
                  'Apply Filters',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
