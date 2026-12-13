import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/weekend_provider.dart';
import '../../models/models.dart';
import '../../theme/app_theme.dart';
import '../../widgets/weekend_design_system.dart';
import '../../widgets/weekend_empty_state.dart';
import '../../widgets/weekend_states.dart';
import '../../services/location_service.dart';
import '../../providers/interactions_provider.dart';
import '../../providers/feature_providers.dart';
import '../likes/likes_screen.dart';
import '../profile/profile_screen.dart';
import '../discovery/discover_screen.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentIndex = 0;
  bool _showLocationBanner = false;

  /// The tab stack.
  ///
  /// Five primary destinations: Discover, Likes, Matches, Chats, Profile.
  /// Explore is no longer a bottom tab; it remains reachable at the
  /// existing `/explore` route (from Discover's filter sheet and empty
  /// state), as is Weekend Plans at `/plans`. Notifications likewise
  /// remains a reachable route at `/notifications`.
  ///
  /// Each surface is embedded rather than pushed so switching tabs preserves
  /// their scroll position and loaded pages, which is the point of an
  /// IndexedStack.
  List<Widget> get _screens => [
    const DiscoverScreen(),
    // Embedded rather than pushed so switching tabs preserves their scroll
    // position and loaded pages.
    LikesScreen(onOpenDiscover: () => setState(() => _currentIndex = 0)),
    MatchesScreen(onDiscoverTap: () => setState(() => _currentIndex = 0)),
    // Chats: the same match data, filtered to conversations that have
    // started (a message exists or something is unread). Matches keeps
    // everyone; Chats is where talking happens.
    MatchesScreen(
      conversationsOnly: true,
      onDiscoverTap: () => setState(() => _currentIndex = 0),
    ),
    const ProfileTabScreen(),
  ];
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadInitialData();
      // Ask the server whether a Swipe Surge is live in the user's own
      // city. The banner below only ever shows what the server reports -
      // never a simulated surge.
      ref.read(surgeProvider.notifier).refresh();
    });
  }

  Future<void> _loadInitialData() async {
    final notifier = ref.read(weekendProvider.notifier);
    notifier.loadCurrentUser();
    notifier.loadDiscoveryProfiles();
    notifier.loadReferralData();
    notifier.loadCrossedPaths();
    notifier.loadMatches();
    notifier.loadPlans();
    // Drives the Alerts tab badge. The count is a single indexed COUNT, not a
    // table read, so it is cheap enough to run at every home mount.
    ref.read(unreadCountProvider.notifier).refresh();
    final hasPerms = await LocationService.hasPermission();
    if (mounted) {
      setState(() {
        _showLocationBanner = !hasPerms;
      });
    }
    if (hasPerms) {
      ref.read(weekendProvider.notifier).updateLocationIfNeeded();
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(weekendProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: WeekendAtmosphere(
        // The location banner is in layout flow (not a Stack overlay), so
        // it pushes tab content down instead of covering screen titles,
        // the first chat row and profile headers on every tab.
        child: Column(
          children: [
            if (_showLocationBanner) _buildLocationBanner(),
            Expanded(
              child: IndexedStack(index: _currentIndex, children: _screens),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNav(state),
    );
  }

  Widget _buildLocationBanner() {
    final theme = Theme.of(context);
    return SafeArea(
      bottom: false,
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: WeekendGlass(
            radius: WeekendRadius.md,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  ),
                  child: Icon(
                    Icons.location_on_rounded,
                    color: theme.colorScheme.primary,
                    size: 18,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Enable location to discover people nearby',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () async {
                    final granted = await LocationService.requestPermission();
                    if (granted) {
                      setState(() => _showLocationBanner = false);
                      ref
                          .read(weekendProvider.notifier)
                          .updateLocationIfNeeded();
                    }
                  },
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 48),
                  ),
                  child: const Text('Allow'),
                ),
                IconButton(
                  tooltip: 'Location settings',
                  onPressed: () => context.go('/location-settings'),
                  icon: Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomNav(WeekendState state) {
    final theme = Theme.of(context);
    return WeekendGlassNavigationBar(
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);
        },
        backgroundColor: Colors.transparent,
        elevation: 0,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: theme.colorScheme.primary,
        unselectedItemColor: theme.colorScheme.onSurfaceVariant.withValues(
          alpha: 0.72,
        ),
        selectedLabelStyle: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w700,
        ),
        unselectedLabelStyle: theme.textTheme.labelSmall,
        items: [
          BottomNavigationBarItem(
            icon: Semantics(
              label: 'Discover tab',
              child: Icon(
                _currentIndex == 0
                    ? Icons.weekend_rounded
                    : Icons.weekend_outlined,
              ),
            ),
            label: 'Discover',
            tooltip: 'Discover',
          ),
          BottomNavigationBarItem(
            icon: Semantics(
              label: 'Likes tab',
              child: Icon(
                _currentIndex == 1
                    ? Icons.star_rounded
                    : Icons.star_outline_rounded,
              ),
            ),
            label: 'Likes',
            tooltip: 'People who liked you',
          ),
          BottomNavigationBarItem(
            icon: Semantics(
              label: 'Matches tab',
              child: Icon(
                _currentIndex == 2
                    ? Icons.people_rounded
                    : Icons.people_outline_rounded,
              ),
            ),
            label: 'Matches',
            tooltip: 'Your mutual matches',
          ),
          BottomNavigationBarItem(
            icon: Semantics(
              label: 'Chats tab',
              child: Stack(
                children: [
                  Icon(
                    _currentIndex == 3
                        ? Icons.chat_bubble_rounded
                        : Icons.chat_bubble_outline_rounded,
                  ),
                  if (state.matches.any((m) => m.unreadCount > 0))
                    Positioned(
                      right: 0,
                      top: 0,
                      child: Semantics(
                        label:
                            '${state.matches.fold(0, (sum, m) => sum + m.unreadCount)} unread messages',
                        child: Container(
                          padding: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 16,
                            minHeight: 16,
                          ),
                          child: Text(
                            '${state.matches.fold(0, (sum, m) => sum + m.unreadCount)}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            label: 'Chats',
            tooltip: 'Messages and matches',
          ),
          BottomNavigationBarItem(
            icon: Semantics(
              label: 'Profile tab',
              child: Icon(
                _currentIndex == 4
                    ? Icons.person_rounded
                    : Icons.person_outline_rounded,
              ),
            ),
            label: 'Profile',
            tooltip: 'Profile',
          ),
        ],
      ),
    );
  }
}

class MatchesScreen extends ConsumerWidget {
  final VoidCallback? onDiscoverTap;

  /// Chats tab: show only matches whose conversation has started (they
  /// have a real last message or unread mail). The Matches tab shows
  /// everyone. Derived from the same `MatchItem` data - no extra fetch.
  final bool conversationsOnly;

  const MatchesScreen({
    super.key,
    this.onDiscoverTap,
    this.conversationsOnly = false,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Phase F: watch only the fields this screen renders.
    final (matches, isLoadingMatches, matchesError) = ref.watch(
      weekendProvider.select(
        (s) => (s.matches, s.isLoadingMatches, s.matchesError),
      ),
    );
    final visible = conversationsOnly
        ? matches
              .where(
                (m) =>
                    m.unreadCount > 0 ||
                    (m.lastMessage.isNotEmpty &&
                        m.lastMessage != 'No messages yet'),
              )
              .toList()
        : matches;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: matches.isEmpty && isLoadingMatches
            ? const WeekendLoadingState(message: 'Loading matches…')
            : matches.isEmpty && matchesError != null
            ? WeekendErrorState(
                message: matchesError,
                onRetry: () => ref.read(weekendProvider.notifier).loadMatches(),
              )
            : visible.isEmpty
            ? WeekendEmptyState(
                icon: Icons.chat_bubble_outline_rounded,
                title: conversationsOnly ? 'No Chats Yet' : 'No Matches Yet',
                subtitle: conversationsOnly
                    ? 'When a match starts talking, the conversation will show up here.'
                    : 'Start discovering profiles to find your matches!',
                actionLabel: 'Discover',
                onAction: onDiscoverTap,
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final match = visible[index];
                  return MatchCard(match: match);
                },
              ),
      ),
    );
  }
}

class ProfileTabScreen extends StatelessWidget {
  const ProfileTabScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return const ProfileScreen();
  }
}

/// Avatar that gracefully handles profiles with no photos yet â€” it renders a
/// placeholder icon instead of attempting to load an empty image URL.
class _MatchAvatar extends StatelessWidget {
  final List<String> photos;
  const _MatchAvatar({required this.photos});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final photo = photos.isNotEmpty ? photos.first : null;
    if (photo == null || photo.isEmpty) {
      return CircleAvatar(
        radius: 28,
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
        child: Icon(
          Icons.person_rounded,
          color: theme.colorScheme.onSurfaceVariant,
          size: 28,
        ),
      );
    }
    return CircleAvatar(
      radius: 28,
      backgroundImage: CachedNetworkImageProvider(photo),
    );
  }
}

class MatchCard extends StatelessWidget {
  final MatchItem match;
  const MatchCard({super.key, required this.match});

  /// One honest status chip while a match has never been opened: whose turn
  /// it is, or that the window passed. Derived only from `get_matches_for_user`
  /// data; nothing is shown for started conversations or legacy matches.
  Widget? _windowChip(BuildContext context) {
    if (match.lastMessage.isNotEmpty &&
        match.lastMessage != 'No messages yet') {
      return null;
    }
    final theme = Theme.of(context);
    final (String label, Color color) chipInfo;
    switch (match.initiationStatus) {
      case 'awaiting_you':
        chipInfo = ('Your turn to open', theme.colorScheme.tertiary);
        break;
      case 'awaiting_them':
        chipInfo = (
          'Their opening message',
          theme.colorScheme.onSurfaceVariant,
        );
        break;
      case 'expired':
        chipInfo = ('Window expired · rematch?', theme.colorScheme.error);
        break;
      default:
        return null;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: chipInfo.$2.withValues(alpha: 0.18),
        borderRadius: const BorderRadius.all(Radius.circular(12)),
      ),
      child: Text(
        chipInfo.$1,
        style: TextStyle(color: chipInfo.$2, fontSize: 11),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chip = _windowChip(context);
    return Semantics(
      button: true,
      label:
          'Conversation with ${match.user.name}'
          '${match.unreadCount > 0 ? ', ${match.unreadCount} unread' : ''}',
      child: GestureDetector(
        // Routed through GoRouter rather than a bare `Navigator.push` so a
        // conversation is addressable at /chat/:matchId and a notification
        // deep link lands on exactly the same screen.
        onTap: () => context.push('/chat/${match.id}'),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.66 : 0.78,
            ),
            borderRadius: BorderRadius.circular(WeekendRadius.md),
            border: Border.all(
              color: theme.colorScheme.outlineVariant.withValues(alpha: 0.45),
            ),
          ),
          child: Row(
            children: [
              _MatchAvatar(photos: match.user.photos),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      match.user.name,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      match.lastMessage.isEmpty
                          ? 'Start chatting!'
                          : match.lastMessage,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (match.unreadCount > 0)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary,
                    borderRadius: const BorderRadius.all(Radius.circular(12)),
                  ),
                  child: Text(
                    '${match.unreadCount}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                )
              else
                chip ?? const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }
}
