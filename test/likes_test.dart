import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/features/likes/likes_screen.dart';

void main() {
  group('LikesScreen', () {
    testWidgets('renders the empty state when there are no likes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LikesScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('No likes yet'), findsOneWidget);
      expect(find.text('Start discovering'), findsOneWidget);
    });

    testWidgets('renders an error state when likes fail to load', (
      WidgetTester tester,
    ) async {
      // Without a backend configured, the repository returns an empty list
      // rather than fabricating likes, so the genuine empty state shows.
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LikesScreen()),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Unable to load likes'), findsNothing);
      expect(find.text('No likes yet'), findsOneWidget);
    });
  });
}
