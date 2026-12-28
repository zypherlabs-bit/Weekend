import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/features/chat/match_conversation_screen.dart';
import 'package:weekend/features/discovery/discover_screen.dart';
import 'package:weekend/features/home/home_screen.dart';
import 'package:weekend/features/plans/plans_screen.dart';
import 'package:weekend/models/models.dart';
import 'package:weekend/providers/weekend_provider.dart';
import 'package:weekend/repositories/date_ideas_repository.dart';
import 'package:weekend/repositories/discovery_repository.dart';
import 'package:weekend/repositories/match_repository.dart';
import 'package:weekend/repositories/message_repository.dart';
import 'package:weekend/repositories/plan_repository.dart';
import 'package:weekend/repositories/profile_repository.dart';
import 'package:weekend/repositories/safety_repository.dart';
import 'package:weekend/widgets/weekend_states.dart';

/// A [WeekendNotifier] seeded with a fixed state whose load methods are
/// counted no-ops, so screen loading/error branches can be exercised
/// without a backend.
class _FakeWeekendNotifier extends WeekendNotifier {
  _FakeWeekendNotifier(WeekendState initialState)
    : super(
        discoveryRepository: DiscoveryRepository(),
        profileRepository: ProfileRepository(),
        matchRepository: MatchRepository(),
        messageRepository: MessageRepository(),
        planRepository: PlanRepository(),
        safetyRepository: SafetyRepository(),
        dateIdeasRepository: DateIdeasRepository(),
        initialState: initialState,
      );

  int loadDiscoveryCalls = 0;
  int loadMatchesCalls = 0;
  int loadPlansCalls = 0;

  @override
  Future<void> loadDiscoveryProfiles() async => loadDiscoveryCalls++;

  @override
  Future<void> loadMatches() async => loadMatchesCalls++;

  @override
  Future<void> loadPlans() async => loadPlansCalls++;
}

WeekendState _state({
  bool isLoadingDiscovery = false,
  String? discoveryError,
  bool isLoadingMatches = false,
  String? matchesError,
  bool isLoadingPlans = false,
  String? plansError,
  List<UserProfile> deckProfiles = const [],
}) {
  return WeekendState(
    currentUser: WeekendState.initial().currentUser,
    referralData: const ReferralData(code: ''),
    selectedMode: DiscoveryMode.forYou,
    deckProfiles: deckProfiles,
    isLoadingDiscovery: isLoadingDiscovery,
    discoveryError: discoveryError,
    isLoadingMatches: isLoadingMatches,
    matchesError: matchesError,
    isLoadingPlans: isLoadingPlans,
    plansError: plansError,
  );
}

UserProfile _deckProfile() => UserProfile(
  id: 'user_1',
  name: 'Jordan',
  age: 28,
  gender: 'Woman',
  photos: const [],
  city: 'Pune',
  bio: 'Weekend hiker.',
  relationshipIntent: 'Dating',
  interests: const ['Coffee'],
  isPhotoVerified: true,
  trustScore: 50,
);

Widget _app(Widget home, _FakeWeekendNotifier notifier) {
  return ProviderScope(
    overrides: [weekendProvider.overrideWith((ref) => notifier)],
    // DiscoverScreen normally lives inside HomeScreen's Scaffold (which
    // provides the Material its InkWells need); mirror that here.
    child: MaterialApp(home: Scaffold(body: home)),
  );
}

void main() {
  group('WeekendLoadingState (F-004/F-008)', () {
    testWidgets('renders spinner, message and semantics label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: WeekendLoadingState(message: 'Loading profiles…'),
          ),
        ),
      );

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('Loading profiles…'), findsOneWidget);
      expect(find.bySemanticsLabel('Loading profiles…'), findsWidgets);
    });

    testWidgets('renders without a message', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: WeekendLoadingState())),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  });

  group('WeekendState async fields', () {
    test('defaults to not-loading with no errors', () {
      final s = WeekendState.initial();
      expect(s.isLoadingDiscovery, isFalse);
      expect(s.discoveryError, isNull);
      expect(s.isLoadingMatches, isFalse);
      expect(s.matchesError, isNull);
      expect(s.isLoadingPlans, isFalse);
      expect(s.plansError, isNull);
    });

    test('copyWith clear flags clear only the named error', () {
      final s = _state(
        discoveryError: 'd',
        matchesError: 'm',
        plansError: 'p',
      ).copyWith(clearDiscoveryError: true, isLoadingDiscovery: true);
      expect(s.discoveryError, isNull);
      expect(s.matchesError, 'm');
      expect(s.plansError, 'p');
      expect(s.isLoadingDiscovery, isTrue);
    });
  });

  group('DiscoverScreen async states', () {
    testWidgets('shows loading instead of empty while loading', (tester) async {
      final notifier = _FakeWeekendNotifier(_state(isLoadingDiscovery: true));
      await tester.pumpWidget(_app(const DiscoverScreen(), notifier));
      await tester.pump();

      expect(find.text('Loading profiles…'), findsOneWidget);
      expect(find.text('No profiles right now'), findsNothing);
    });

    testWidgets('shows error with retry instead of empty on failure', (
      tester,
    ) async {
      final notifier = _FakeWeekendNotifier(
        _state(
          discoveryError:
              'Profiles could not be loaded. Check your connection.',
        ),
      );
      await tester.pumpWidget(_app(const DiscoverScreen(), notifier));
      await tester.pump();

      expect(
        find.text('Profiles could not be loaded. Check your connection.'),
        findsOneWidget,
      );
      expect(find.text('No profiles right now'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(notifier.loadDiscoveryCalls, 1);
    });

    // Full-screen redesign: the old mode-tab header row is gone from the
    // layout. Modes/radius/Explore/Plans live in the filter sheet behind
    // the single floating tune button; the photograph owns the surface.
    testWidgets('no filter row over the deck; floating tune button only', (
      tester,
    ) async {
      final notifier = _FakeWeekendNotifier(
        _state(deckProfiles: [_deckProfile()]),
      );
      await tester.pumpWidget(_app(const DiscoverScreen(), notifier));
      await tester.pump();

      expect(find.text('For You'), findsNothing);
      expect(find.text('Nearby'), findsNothing);
      expect(find.text('Around Me'), findsNothing);
      expect(find.text('City'), findsNothing);
      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
      expect(find.text('Jordan, 28'), findsOneWidget);
      expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);
    });
  });

  group('MatchesScreen async states', () {
    testWidgets('shows error with retry when matches fail', (tester) async {
      final notifier = _FakeWeekendNotifier(
        _state(
          matchesError:
              'Your matches could not be loaded. Check your connection.',
        ),
      );
      await tester.pumpWidget(_app(const MatchesScreen(), notifier));
      await tester.pump();

      expect(
        find.text('Your matches could not be loaded. Check your connection.'),
        findsOneWidget,
      );
      expect(find.text('No Matches Yet'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(notifier.loadMatchesCalls, 1);
    });
  });

  group('PlansScreen async states', () {
    testWidgets('shows loading instead of empty while loading', (tester) async {
      final notifier = _FakeWeekendNotifier(_state(isLoadingPlans: true));
      await tester.pumpWidget(_app(const PlansScreen(), notifier));
      await tester.pump();

      expect(find.text('Loading plans…'), findsOneWidget);
      expect(find.text('No Plans Yet'), findsNothing);
    });

    testWidgets('shows error with retry when plans fail', (tester) async {
      final notifier = _FakeWeekendNotifier(
        _state(
          plansError:
              'Your Weekend Plans could not be loaded. Check your connection.',
        ),
      );
      await tester.pumpWidget(_app(const PlansScreen(), notifier));
      await tester.pump();

      expect(
        find.text(
          'Your Weekend Plans could not be loaded. Check your connection.',
        ),
        findsOneWidget,
      );
      expect(find.text('No Plans Yet'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(notifier.loadPlansCalls, 1);
    });
  });

  group('MatchConversationScreen async states', () {
    testWidgets('shows error with retry instead of endless spinner', (
      tester,
    ) async {
      final notifier = _FakeWeekendNotifier(
        _state(
          matchesError:
              'Your matches could not be loaded. Check your connection.',
        ),
      );
      await tester.pumpWidget(
        _app(const MatchConversationScreen(matchId: 'missing'), notifier),
      );
      await tester.pump();
      await tester.pump();

      expect(
        find.text('Your matches could not be loaded. Check your connection.'),
        findsOneWidget,
      );
      expect(find.text('Conversation unavailable'), findsNothing);

      await tester.tap(find.text('Try again'));
      await tester.pump();
      expect(notifier.loadMatchesCalls, greaterThanOrEqualTo(1));
    });

    testWidgets('shows labelled loading while matches load', (tester) async {
      final notifier = _FakeWeekendNotifier(_state(isLoadingMatches: true));
      await tester.pumpWidget(
        _app(const MatchConversationScreen(matchId: 'missing'), notifier),
      );
      await tester.pump();

      expect(find.text('Loading conversation…'), findsOneWidget);
    });
  });
}
