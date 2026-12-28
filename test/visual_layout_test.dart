import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/features/discovery/discover_screen.dart';
import 'package:weekend/features/discovery/widgets/swipe_deck.dart';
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

  @override
  Future<void> loadDiscoveryProfiles() async {}
  @override
  Future<void> loadMatches() async {}
  @override
  Future<void> loadPlans() async {}
}

UserProfile _profile() => UserProfile(
  id: 'user_1',
  name: 'Jordan',
  age: 28,
  gender: 'Woman',
  photos: const [],
  city: 'Pune',
  relationshipIntent: 'Dating',
  interests: const [],
  isPhotoVerified: false,
  trustScore: 50,
);

WeekendState _state({List<UserProfile> deck = const []}) => WeekendState(
  currentUser: WeekendState.initial().currentUser,
  referralData: const ReferralData(code: ''),
  selectedMode: DiscoveryMode.forYou,
  deckProfiles: deck,
);

Widget _app(Widget home, WeekendState state) {
  return ProviderScope(
    overrides: [
      weekendProvider.overrideWith((ref) => _FakeWeekendNotifier(state)),
    ],
    child: MaterialApp(home: Scaffold(body: home)),
  );
}

void _setSurface(WidgetTester tester, double w, double h) {
  tester.view.physicalSize = ui.Size(w, h);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

/// Phase D visual regression: primary screens must lay out without
/// overflow exceptions at phone, landscape-phone, tablet and desktop
/// sizes, and the discovery deck must not stretch full-bleed on wide
/// screens.
void main() {
  const sizes = <(String, double, double)>[
    ('phone portrait', 360, 640),
    ('phone landscape', 640, 360),
    ('small phone', 320, 560),
    // Full-screen Discover redesign target sizes.
    ('spec 320x568', 320, 568),
    ('spec 360x800', 360, 800),
    ('spec 393x852', 393, 852),
    ('spec 432x932', 432, 932),
    ('tablet portrait', 600, 900),
    ('desktop', 1280, 800),
  ];

  for (final (name, w, h) in sizes) {
    testWidgets('Discover empty state lays out at $name (${w}x$h)', (
      tester,
    ) async {
      _setSurface(tester, w, h);
      await tester.pumpWidget(_app(const DiscoverScreen(), _state()));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: name);
    });

    testWidgets('Discover deck lays out at $name (${w}x$h)', (tester) async {
      _setSurface(tester, w, h);
      await tester.pumpWidget(
        _app(const DiscoverScreen(), _state(deck: [_profile()])),
      );
      await tester.pump();
      expect(tester.takeException(), isNull, reason: name);
    });

    testWidgets('Plans lays out at $name (${w}x$h)', (tester) async {
      _setSurface(tester, w, h);
      await tester.pumpWidget(_app(const PlansScreen(), _state()));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: name);
    });

    testWidgets('Matches lays out at $name (${w}x$h)', (tester) async {
      _setSurface(tester, w, h);
      await tester.pumpWidget(_app(const MatchesScreen(), _state()));
      await tester.pump();
      expect(tester.takeException(), isNull, reason: name);
    });
  }

  // Full-screen redesign: the photograph covers the entire available
  // area at every width. The old Phase D 560dp cap (a small centred card
  // on wide screens) is intentionally gone - on a phone the deck is the
  // whole screen, and wide screens get the same edge-to-edge treatment
  // instead of empty margins around a card.
  testWidgets('deck uses full width on desktop width', (tester) async {
    _setSurface(tester, 1280, 800);
    await tester.pumpWidget(
      _app(const DiscoverScreen(), _state(deck: [_profile()])),
    );
    await tester.pump();
    expect(tester.getSize(find.byType(SwipeDeck)).width, 1280);
    expect(tester.getSize(find.byType(SwipeDeck)).height, 800);
  });

  testWidgets('deck uses full phone width', (tester) async {
    _setSurface(tester, 360, 640);
    await tester.pumpWidget(
      _app(const DiscoverScreen(), _state(deck: [_profile()])),
    );
    await tester.pump();
    final deckWidth = tester.getSize(find.byType(SwipeDeck)).width;
    expect(deckWidth, 360);
  });
}
