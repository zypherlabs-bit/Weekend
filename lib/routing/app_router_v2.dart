import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/models.dart';
import '../providers/auth_provider.dart';
import '../providers/vpn_security_provider.dart';

import '../features/onboarding/onboarding_screen.dart';
import '../features/auth/auth_screen.dart';
import '../features/auth/forgot_password_screen.dart';
import '../features/auth/reset_password_screen.dart';
import '../features/auth/confirm_email_screen.dart';
import '../features/auth/mfa_challenge_screen.dart';
import '../features/auth/mfa_enrollment_screen.dart';
import '../features/auth/security_setup_screen.dart';
import '../features/auth/signup_wizard_screen.dart';
import '../features/home/home_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/profile_viewer_screen.dart';
import '../features/profile/edit_profile_screen.dart';
import '../features/discovery/discover_screen.dart';
import '../providers/feature_providers.dart';
import '../providers/weekend_provider.dart';
import '../features/discovery/explore_screen.dart';
import '../features/discovery/preferred_match_screen.dart';
import '../features/discovery/location_permission_screen.dart';
import '../features/discovery/location_settings_screen.dart';
import '../features/discovery/search_screen.dart';
import '../features/likes/likes_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/chat/match_conversation_screen.dart';
import '../features/qr/qr.dart';
import '../features/safety/safety_center_screen.dart';
import '../features/settings/notification_settings_screen.dart';
import '../features/settings/permissions_screen.dart';
import '../features/plans/plans_screen.dart';
import '../features/security/vpn_blocked_screen.dart';
import '../widgets/weekend_design_system.dart';
import '../theme/app_theme.dart';
import 'vpn_route_guard.dart';

/// Bridges the Riverpod auth and VPN security state into GoRouter's refresh
/// hook.
class _AuthRefreshNotifier extends ChangeNotifier {
  _AuthRefreshNotifier(Ref ref) {
    ref.listen<WeekendAuthState>(authStateProvider, (previous, next) {
      if (previous?.isAuthenticated == next.isAuthenticated &&
          previous?.isLoading == next.isLoading &&
          previous?.needsProfileSetup == next.needsProfileSetup &&
          previous?.needsMfaChallenge == next.needsMfaChallenge &&
          previous?.awaitingEmailConfirmation ==
              next.awaitingEmailConfirmation) {
        return;
      }
      notifyListeners();
    });
    ref.listen<VpnSecurityState>(vpnSecurityProvider, (previous, next) {
      if (previous?.routingFingerprint == next.routingFingerprint) return;
      notifyListeners();
    });
  }
}

final appRouterProvider = Provider<GoRouter>((ref) {
  final refresh = _AuthRefreshNotifier(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: '/',
    refreshListenable: refresh,
    redirect: (context, state) {
      final authState = ref.read(authStateProvider);
      final isAuthenticated = authState.isAuthenticated;
      final isLoading = authState.isLoading;

      final location = state.matchedLocation;
      final isSplash = location == '/';
      final isOnboarding = location == '/onboarding';
      final isAuth = location == '/auth';
      final isSignup = location == '/signup';
      final isMfa = location == '/mfa-challenge';
      final isConfirmEmail = location == '/confirm-email';
      final isPersonalDetails = location == '/edit-profile';
      final isSecuritySetup = location == '/security-setup';
      final isResetPassword = location == '/reset-password';

      if (authState.needsMfaChallenge && !isMfa) return '/mfa-challenge';
      if (!authState.needsMfaChallenge && isMfa) {
        return isAuthenticated ? '/home' : '/auth';
      }

      final isGuestScreen =
          isOnboarding || isAuth || isSignup || isConfirmEmail;
      final isEntryScreen = isSplash || isGuestScreen;

      if (isAuth && state.uri.queryParameters['mode'] == 'signup') {
        return '/signup?from=onboarding';
      }

      if (isLoading) {
        final canHoldProgress = isSplash || isGuestScreen;
        return canHoldProgress ? null : '/';
      }

      if (!isAuthenticated) {
        if (isGuestScreen || isMfa) return null;
        return '/onboarding';
      }

      final vpnState = ref.read(vpnSecurityProvider);
      final accessConfirmed = vpnState.accessConfirmed;
      final vpnTarget = vpnRedirectTarget(
        location: state.uri.toString(),
        blocksProtectedContent: vpnState.blocksProtectedContent,
        accessConfirmed: accessConfirmed,
        isAuthenticated: isAuthenticated,
        restoreLocation: vpnState.restoreLocation,
        onBlocked: (location) {
          ref
              .read(vpnSecurityProvider.notifier)
              .rememberProtectedLocation(location);
        },
      );
      if (vpnTarget != null) return vpnTarget;

      if (authState.isPasswordRecovery && !isResetPassword) {
        return '/reset-password';
      }

      if (authState.needsProfileSetup &&
          !isPersonalDetails &&
          !isSecuritySetup &&
          !isMfa) {
        return '/edit-profile';
      }

      if (isEntryScreen && !authState.needsProfileSetup) return '/home';

      return null;
    },
    routes: [
      // Public routes (no auth required)
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth',
        builder: (context, state) => const AuthScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/signup',
        builder: (context, state) => SignupWizardScreen(
          returnTo: state.uri.queryParameters['from'] == 'auth'
              ? '/auth'
              : '/onboarding',
        ),
      ),
      GoRoute(
        path: '/confirm-email',
        builder: (context, state) => const ConfirmEmailScreen(),
      ),
      GoRoute(
        path: '/security-setup',
        builder: (context, state) => const SecuritySetupScreen(),
      ),
      GoRoute(
        path: '/mfa-challenge',
        builder: (context, state) => const MfaChallengeScreen(),
      ),
      GoRoute(
        path: '/mfa-enrollment',
        builder: (context, state) => const MfaEnrollmentScreen(),
      ),
      GoRoute(
        path: '/vpn-blocked',
        builder: (context, state) => const VpnBlockedScreen(),
      ),

      // Protected shell route with 5-tab bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _HomeShell(navigationShell: navigationShell);
        },
        branches: [
          // Tab 0: Discover
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const DiscoverScreen(),
                routes: [
                  GoRoute(
                    path: 'viewer',
                    builder: (context, state) {
                      final index = int.tryParse(
                          state.uri.queryParameters['index'] ?? '') ?? 0;
                      return ProfileViewerScreen(initialIndex: index);
                    },
                  ),
                ],
              ),
            ],
          ),
          // Tab 1: Explore
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                builder: (context, state) => const ExploreScreen(),
              ),
            ],
          ),
          // Tab 2: Likes
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/likes',
                builder: (context, state) => const LikesScreen(),
              ),
            ],
          ),
          // Tab 3: Chats (Matches + Messages)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/matches',
                builder: (context, state) => const MatchesScreen(),
                routes: [
                  GoRoute(
                    path: 'chat/:matchId',
                    builder: (context, state) => MatchConversationScreen(
                      matchId: state.pathParameters['matchId'] ?? '',
                    ),
                  ),
                ],
              ),
            ],
          ),
          // Tab 4: Profile
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/profile',
                builder: (context, state) => const ProfileScreen(),
                routes: [
                  GoRoute(
                    path: 'viewer',
                    builder: (context, state) {
                      final index = int.tryParse(
                          state.uri.queryParameters['index'] ?? '') ?? 0;
                      return ProfileViewerScreen(initialIndex: index);
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),

      // Authenticated feature routes (outside shell for modal presentation)
      GoRoute(
        path: '/edit-profile',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/preferred-match',
        builder: (context, state) => const PreferredMatchScreen(),
      ),
      GoRoute(
        path: '/location-permission',
        builder: (context, state) => const LocationPermissionScreen(),
      ),
      GoRoute(
        path: '/location-settings',
        builder: (context, state) => const LocationSettingsScreen(),
      ),
      GoRoute(
        path: '/qr-invite',
        builder: (context, state) => const QRInviteScreen(),
      ),
      GoRoute(
        path: '/qr-scanner',
        builder: (context, state) => const QRScannerScreen(),
      ),
      GoRoute(
        path: '/open-source',
        builder: (context, state) => const AboutOpenSourceScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/safety-center',
        builder: (context, state) => const SafetyCenterScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const NotificationCentreScreen(),
      ),
      GoRoute(
        path: '/notification-settings',
        builder: (context, state) => const NotificationSettingsScreen(),
      ),
      GoRoute(
        path: '/permissions',
        builder: (context, state) => const PermissionsScreen(),
      ),
      GoRoute(
        path: '/plans',
        builder: (context, state) => const PlansScreen(),
      ),
      GoRoute(
        path: '/chat/:matchId',
        builder: (context, state) => MatchConversationScreen(
          matchId: state.pathParameters['matchId'] ?? '',
        ),
      ),
      GoRoute(
        path: '/plans',
        builder: (context, state) => const PlansScreen(),
      ),
    ],
  );
});

/// Shell widget that provides the bottom navigation bar for the 5-tab layout.
class _HomeShell extends ConsumerWidget {
  final StatefulNavigationShell navigationShell;

  const _HomeShell({required this.navigationShell});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(weekendProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: WeekendAtmosphere(
        child: navigationShell,
      ),
      bottomNavigationBar: WeekendGlassNavigationBar(
        child: BottomNavigationBar(
          currentIndex: navigationShell.currentIndex,
          onTap: (index) => _onTabTapped(navigationShell, index),
          backgroundColor: Colors.transparent,
          elevation: 0,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: theme.colorScheme.primary,
          unselectedItemColor:
              theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.72),
          selectedLabelStyle: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
          ),
          unselectedLabelStyle: theme.textTheme.labelSmall,
          items: [
            BottomNavigationBarItem(
              icon: Semantics(
                label: 'Discover tab',
                child: Icon(
                  navigationShell.currentIndex == 0
                      ? Icons.weekend_rounded
                      : Icons.weekend_outlined,
                ),
              ),
              label: 'Discover',
              tooltip: 'Discover',
            ),
            BottomNavigationBarItem(
              icon: Semantics(
                label: 'Explore tab',
                child: Icon(
                  navigationShell.currentIndex == 1
                      ? Icons.explore_rounded
                      : Icons.explore_outlined,
                ),
              ),
              label: 'Explore',
              tooltip: 'Explore',
            ),
            BottomNavigationBarItem(
              icon: Semantics(
                label: 'Likes tab',
                child: Icon(
                  navigationShell.currentIndex == 2
                      ? Icons.star_rounded
                      : Icons.star_outline_rounded,
                ),
              ),
              label: 'Likes',
              tooltip: 'People who liked you',
            ),
            BottomNavigationBarItem(
              icon: Semantics(
                label: 'Chats tab',
                child: Stack(
                  children: [
                    Icon(
                      navigationShell.currentIndex == 3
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
                  navigationShell.currentIndex == 4
                      ? Icons.person_rounded
                      : Icons.person_outline_rounded,
                ),
              ),
              label: 'Profile',
              tooltip: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  void _onTabTapped(StatefulNavigationShell shell, int index) {
    shell.goBranch(
      index,
      // Return to the initial route of the branch when re-selecting the tab
      initialLocation: index == shell.currentIndex,
    );
  }
}

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: WeekendAtmosphere(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(28),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: WeekendMotion.gentle,
                curve: WeekendMotion.curve,
                builder: (context, value, child) => Opacity(
                  opacity: value,
                  child: Transform.scale(
                    scale: 0.96 + (0.04 * value),
                    child: child,
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const WeekendLogo(
                      size: 126,
                      showWordmark: true,
                      tagline: 'Make every weekend brighter.',
                      glow: true,
                    ),
                    const SizedBox(height: 42),
                    SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Preparing your weekend…',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}