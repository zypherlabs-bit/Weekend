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
      await tester.pump();

      expect(captured, SwipeDirection.like);
    });

    testWidgets('calls onAction with superLike when the star button is tapped', (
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

      await tester.tap(find.byIcon(Icons.star_rounded));
      await tester.pump();

      expect(captured, SwipeDirection.superLike);
    });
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
          home: Scaffold(
            body: const InterestChip(label: 'Coffee'),
          ),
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
          home: Scaffold(
            body: const LoadingSkeleton(height: 20, width: 100),
          ),
        ),
      );

      expect(find.byType(LoadingSkeleton), findsOneWidget);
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
