import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/config/feature_flags.dart';
import 'package:weekend/features/onboarding/onboarding_screen.dart';

void main() {
  group('Onboarding guest entry (F-024)', () {
    test('guest mode is off unless explicitly compiled in', () {
      // Default builds must not advertise anonymous sign-in: the live
      // backend has it disabled. Enabling it is an explicit backend +
      // build decision (--dart-define=GUEST_MODE_ENABLED=true).
      expect(FeatureFlags.guestModeEnabled, isFalse);
    });

    testWidgets('does not render a non-functional Explore as Guest button', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: OnboardingScreen())),
      );
      await tester.pump();

      expect(find.text('Explore as Guest'), findsNothing);
      // The working entry points stay visible.
      expect(find.text('Already have an account? Sign in'), findsOneWidget);
      expect(find.text('Next'), findsOneWidget);
    });
  });
}
