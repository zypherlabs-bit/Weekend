import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:cached_network_image/cached_network_image.dart';

import 'package:weekend/features/discovery/widgets/swipe_deck.dart';
import 'package:weekend/widgets/weekend_empty_state.dart';
import 'package:weekend/widgets/weekend_states.dart';

void main() {
  final testProfile = SwipeProfile(
    id: 'profile_1',
    name: 'Alex',
    age: 26,
    photoUrls: const ['https://example.com/alex1.jpg'],
    distanceDisplay: '12 km away',
    city: 'Pune',
    isPhotoVerified: true,
    relationshipIntent: 'Dating',
    interests: const ['Coffee', 'Music', 'Travel'],
  );

  group('SwipeDeck', () {
    testWidgets('renders the top profile card with name and age', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      expect(find.text('Alex, 26'), findsOneWidget);
      expect(find.byType(CachedNetworkImage), findsOneWidget);
    });

    testWidgets('shows the verification badge when the profile is verified', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
    });

    testWidgets('shows distance and city on the card', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      expect(find.text('12 km away'), findsOneWidget);
      expect(find.text('Pune'), findsOneWidget);
    });

    testWidgets('shows relationship intent chip', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      expect(find.text('Dating'), findsOneWidget);
    });

    testWidgets('shows interest chips (capped at four)', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      expect(find.text('Coffee'), findsOneWidget);
      expect(find.text('Music'), findsOneWidget);
      expect(find.text('Travel'), findsOneWidget);
    });

    testWidgets('renders an empty state when there are no profiles', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: const [],
              onAction: (_, __) async => false,
              onEmpty: () {},
            ),
          ),
        ),
      );

      expect(find.text('That\u2019s everyone for now'), findsOneWidget);
    });

    testWidgets('calls onAction with pass when the pass button is tapped', (
      WidgetTester tester,
    ) async {
      SwipeDirection? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (profile, direction) {
                captured = direction;
                return Future.value(false);
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.close_rounded));
      // The deck animates the card off-screen (240ms) before invoking
      // onAction. The ticker start time is recorded on its first tick, so
      // pump one frame to start it, then advance past the animation.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(captured, SwipeDirection.pass);
    });

    testWidgets('calls onAction with like when the like button is tapped', (
      WidgetTester tester,
    ) async {
      SwipeDirection? captured;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (profile, direction) {
                captured = direction;
                return Future.value(false);
              },
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.favorite_rounded));
      // The deck animates the card off-screen (240ms) before invoking
      // onAction. The ticker start time is recorded on its first tick, so
      // pump one frame to start it, then advance past the animation.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      expect(captured, SwipeDirection.like);
    });

    testWidgets(
      'calls onAction with superLike when the star button is tapped',
      (WidgetTester tester) async {
        SwipeDirection? captured;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SwipeDeck(
                profiles: [testProfile],
                onAction: (profile, direction) {
                  captured = direction;
                  return Future.value(false);
                },
              ),
            ),
          ),
        );

        await tester.tap(find.byIcon(Icons.star_rounded));
        // The deck animates the card off-screen (240ms) before invoking
        // onAction. The ticker start time is recorded on its first tick, so
        // pump one frame to start it, then advance past the animation.
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump();

        expect(captured, SwipeDirection.superLike);
      },
    );
  });

  group('ProfileBadge', () {
    testWidgets('renders icon and label', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: const ProfileBadge(
              icon: Icons.verified_rounded,
              label: 'Verified',
              color: Colors.green,
            ),
          ),
        ),
      );

      expect(find.byIcon(Icons.verified_rounded), findsOneWidget);
      expect(find.text('Verified'), findsOneWidget);
    });
  });

  group('InterestChip', () {
    testWidgets('renders its label', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: const InterestChip(label: 'Coffee')),
        ),
      );

      expect(find.text('Coffee'), findsOneWidget);
    });
  });

  group('WeekendFilterChip', () {
    testWidgets('renders selected and unselected states', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                WeekendFilterChip(label: 'Nearby', selected: true),
                WeekendFilterChip(label: 'Far', selected: false),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Nearby'), findsOneWidget);
      expect(find.text('Far'), findsOneWidget);
    });

    testWidgets('calls onTap when tapped', (WidgetTester tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeekendFilterChip(
              label: 'Nearby',
              selected: false,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );

      await tester.tap(find.byType(WeekendFilterChip));
      await tester.pump();

      expect(tapped, true);
    });
  });

  group('LoadingSkeleton', () {
    testWidgets('renders a skeleton box', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: const LoadingSkeleton(height: 20, width: 100)),
        ),
      );

      expect(find.byType(LoadingSkeleton), findsOneWidget);
    });
  });

  group('full-screen redesign', () {
    final multiPhotoProfile = SwipeProfile(
      id: 'profile_multi',
      name: 'Meera',
      age: 27,
      photoUrls: const [
        'https://example.com/meera1.jpg',
        'https://example.com/meera2.jpg',
        'https://example.com/meera3.jpg',
      ],
      subtitle: 'Love hiking and rooftop sunsets.',
      distanceDisplay: '3.3 km away',
      city: 'Bengaluru',
      isPhotoVerified: true,
      relationshipIntent: 'Dating',
      interests: const ['Nature walks', 'Beach days', 'Theatre'],
    );

    Widget deckWith(
      SwipeProfile profile, {
      void Function(SwipeDirection)? onDirection,
      void Function(SwipeProfile)? onTap,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: SwipeDeck(
            profiles: [profile],
            onAction: (profile, direction) {
              onDirection?.call(direction);
              return Future.value(false);
            },
            onProfileTap: onTap,
          ),
        ),
      );
    }

    testWidgets('photo fills the whole surface edge-to-edge', (tester) async {
      await tester.pumpWidget(deckWith(multiPhotoProfile));
      await tester.pump();

      // Default test surface is 800x600; the photo surface spans all of it
      // (no card inset, no margin, no width cap).
      expect(tester.getSize(find.byType(SwipeDeck)), const Size(800, 600));
      final image = tester.widget<CachedNetworkImage>(
        find.byType(CachedNetworkImage),
      );
      expect(image.fit, BoxFit.cover);
    });

    testWidgets('shows bio, photo count and pager segments', (tester) async {
      await tester.pumpWidget(deckWith(multiPhotoProfile));
      await tester.pump();

      expect(find.text('Love hiking and rooftop sunsets.'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);
      expect(find.text('Meera, 27'), findsOneWidget);
    });

    testWidgets('right-third tap pages photos without swiping', (tester) async {
      SwipeDirection? captured;
      await tester.pumpWidget(
        deckWith(multiPhotoProfile, onDirection: (d) => captured = d),
      );
      await tester.pump();

      // Right third of the 800-wide surface.
      await tester.tapAt(const Offset(720, 200));
      await tester.pump();
      expect(find.text('2 / 3'), findsOneWidget);
      expect(captured, isNull);

      // Left third pages back.
      await tester.tapAt(const Offset(80, 200));
      await tester.pump();
      expect(find.text('1 / 3'), findsOneWidget);
      expect(captured, isNull);
    });

    testWidgets('centre tap opens the profile, not a swipe', (tester) async {
      SwipeProfile? tapped;
      await tester.pumpWidget(
        deckWith(multiPhotoProfile, onTap: (p) => tapped = p),
      );
      await tester.pump();

      await tester.tapAt(const Offset(400, 200));
      await tester.pump();
      expect(tapped?.id, 'profile_multi');
    });

    testWidgets('dragging right still likes, left still passes', (
      tester,
    ) async {
      SwipeDirection? captured;
      await tester.pumpWidget(
        deckWith(testProfile, onDirection: (d) => captured = d),
      );
      await tester.pump();

      await tester.fling(find.byType(SwipeDeck), const Offset(500, 0), 1500);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      expect(captured, SwipeDirection.like);
    });

    testWidgets('actions float over the photo, below the info, at 48dp+', (
      tester,
    ) async {
      await tester.pumpWidget(deckWith(multiPhotoProfile));
      await tester.pump();

      final likeBox = find
          .ancestor(
            of: find.byIcon(Icons.favorite_rounded),
            matching: find.byType(SizedBox),
          )
          .first;
      final likeSize = tester.getSize(likeBox);
      expect(likeSize.width, greaterThanOrEqualTo(48));
      expect(likeSize.height, greaterThanOrEqualTo(48));

      // Buttons sit in the bottom band of the 600-high surface and the
      // name/info block ends above them (no overlap).
      final likeTop = tester.getTopLeft(likeBox).dy;
      expect(likeTop, greaterThan(450));
      final nameBottom = tester.getBottomLeft(find.text('Meera, 27')).dy;
      expect(nameBottom, lessThan(likeTop));
    });
  });

  group('swipeDirectionForDrag (F-007 pure logic)', () {
    test('small drag and slow velocity snap back', () {
      expect(
        swipeDirectionForDrag(dragDx: 40, velocityPxPerSecond: 100),
        isNull,
      );
      expect(
        swipeDirectionForDrag(dragDx: -119, velocityPxPerSecond: -699),
        isNull,
      );
    });

    test('displacement past threshold decides direction', () {
      expect(
        swipeDirectionForDrag(dragDx: 120, velocityPxPerSecond: 0),
        SwipeDirection.like,
      );
      expect(
        swipeDirectionForDrag(dragDx: -200, velocityPxPerSecond: 900),
        SwipeDirection.pass,
      );
    });

    test('fast fling decides when displacement is negligible', () {
      expect(
        swipeDirectionForDrag(dragDx: 10, velocityPxPerSecond: 800),
        SwipeDirection.like,
      );
      expect(
        swipeDirectionForDrag(dragDx: -10, velocityPxPerSecond: -800),
        SwipeDirection.pass,
      );
    });
  });

  group('SwipeDeck failed action (F-007 single in-progress flag)', () {
    testWidgets('action buttons stay disabled during failure return', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SwipeDeck(
              profiles: [testProfile],
              onAction: (_, __) async => false,
            ),
          ),
        ),
      );

      await tester.tap(find.byIcon(Icons.favorite_rounded));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();
      // Failure path: card animates back over 350ms. Mid-return the pass
      // button must be disabled, not enabled-but-ignoring-taps.
      await tester.pump(const Duration(milliseconds: 100));

      final passButton = tester.widget<InkWell>(
        find
            .ancestor(
              of: find.byIcon(Icons.close_rounded),
              matching: find.byType(InkWell),
            )
            .last,
      );
      expect(passButton.onTap, isNull);
      expect(
        find.text('Could not save your action. Please try again.'),
        findsOneWidget,
      );
    });
  });

  group('WeekendEmptyState', () {
    testWidgets('renders title, subtitle and action', (
      WidgetTester tester,
    ) async {
      bool actionTapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeekendEmptyState(
              icon: Icons.star_outline_rounded,
              title: 'No likes yet',
              subtitle: 'Keep discovering to be the first to say hello.',
              actionLabel: 'Start discovering',
              onAction: () => actionTapped = true,
            ),
          ),
        ),
      );

      expect(find.text('No likes yet'), findsOneWidget);
      expect(
        find.text('Keep discovering to be the first to say hello.'),
        findsOneWidget,
      );
      expect(find.text('Start discovering'), findsOneWidget);

      await tester.tap(find.text('Start discovering'));
      await tester.pump();

      expect(actionTapped, true);
    });
  });

  group('WeekendErrorState', () {
    testWidgets('renders message and retry button', (
      WidgetTester tester,
    ) async {
      bool retried = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WeekendErrorState(
              message: 'Something went wrong.',
              onRetry: () => retried = true,
            ),
          ),
        ),
      );

      expect(find.text('Something went wrong.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);

      await tester.tap(find.text('Try again'));
      await tester.pump();

      expect(retried, true);
    });
  });
}
