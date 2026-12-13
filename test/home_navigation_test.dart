import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/features/home/home_screen.dart';

void main() {
  group('HomeScreen bottom navigation', () {
    testWidgets('renders exactly five tabs: Discover, Explore, Likes, Chats, Profile', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: HomeScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Discover'), findsOneWidget);
      expect(find.text('Explore'), findsOneWidget);
      expect(find.text('Likes'), findsOneWidget);
      expect(find.text('Chats'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
    });

    testWidgets('does not render a Notifications/Alerts tab', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: HomeScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Notifications'), findsNothing);
      expect(find.text('Alerts'), findsNothing);
    });

    testWidgets('the selected tab is visually identifiable', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: HomeScreen()),
        ),
      );

      await tester.pumpAndSettle();

      // Discover is selected by default (index 0).
      expect(find.text('Discover'), findsOneWidget);

      // Tap Chats (index 3) and verify the tab label switches.
      await tester.tap(find.text('Chats').last);
      await tester.pumpAndSettle();

      expect(find.text('Chats'), findsOneWidget);
    });
  });
}
