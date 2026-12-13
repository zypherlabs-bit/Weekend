import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/core/widgets/atoms/weekend_checkbox.dart';
import 'package:weekend/core/widgets/atoms/weekend_chip.dart';
import 'package:weekend/core/widgets/atoms/weekend_radio.dart';
import 'package:weekend/core/widgets/atoms/weekend_tag.dart';
import 'package:weekend/features/discovery/widgets/swipe_deck.dart';
import 'package:weekend/features/likes/likes_screen.dart';
import 'package:weekend/models/models.dart';
import 'package:weekend/providers/interactions_provider.dart';
import 'package:weekend/repositories/match_repository.dart';
import 'package:weekend/widgets/weekend_design_system.dart';

/// F-010 regression: every interactive control must be at least 48dp in
/// both dimensions (height for wide buttons/chips). Decorative indicators
/// inside a larger tap target are not measured here.
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: child)),
      ),
    );
    await tester.pump();
  }

  group('F-010 touch targets', () {
    testWidgets('WeekendGlassIconButton is at least 48x48', (tester) async {
      await pump(
        tester,
        WeekendGlassIconButton(
          icon: Icons.tune_rounded,
          semanticLabel: 'Filters',
          onPressed: () {},
        ),
      );
      final size = tester.getSize(find.byType(WeekendGlassIconButton));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('interactive WeekendChip is at least 48 high', (tester) async {
      await pump(tester, WeekendChip(label: 'Nearby', onTap: () {}));
      final size = tester.getSize(find.byType(WeekendChip));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('WeekendFilterChip is at least 48 high', (tester) async {
      await pump(tester, WeekendFilterChip(label: 'Nearby', onTap: () {}));
      final size = tester.getSize(find.byType(WeekendFilterChip));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('interactive WeekendTag is at least 48 high', (tester) async {
      await pump(tester, WeekendTag(label: 'Coffee', onTap: () {}));
      final size = tester.getSize(find.byType(WeekendTag));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('WeekendTag delete target is at least 48 high', (tester) async {
      await pump(tester, WeekendTag(label: 'Coffee', onDeleted: () {}));
      final size = tester.getSize(find.byType(WeekendTag));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('WeekendCheckbox row is at least 48 high', (tester) async {
      await pump(
        tester,
        SizedBox(
          width: 320,
          child: WeekendCheckbox(
            value: false,
            label: 'Coffee dates',
            onChanged: (_) {},
          ),
        ),
      );
      final size = tester.getSize(find.byType(WeekendCheckbox));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('WeekendRadio row is at least 48 high', (tester) async {
      await pump(
        tester,
        SizedBox(
          width: 320,
          child: WeekendRadio<String>(
            value: 'a',
            groupValue: 'b',
            label: 'Serious',
            onChanged: (_) {},
          ),
        ),
      );
      final size = tester.getSize(find.byType(WeekendRadio<String>));
      expect(size.height, greaterThanOrEqualTo(48));
    });

    testWidgets('Likes Pass/Like buttons are at least 48 high', (tester) async {
      final profile = UserProfile(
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
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            receivedLikesProvider.overrideWith(
              (ref) =>
                  _FakeReceivedLikesNotifier(ReceivedLike(profile: profile)),
            ),
          ],
          child: const MaterialApp(home: LikesScreen()),
        ),
      );
      await tester.pump();
      expect(find.text('Pass'), findsOneWidget);
      expect(find.text('Like'), findsOneWidget);
      expect(
        tester.getSize(find.byType(OutlinedButton)).height,
        greaterThanOrEqualTo(48),
        reason: 'Pass button',
      );
      expect(
        tester.getSize(find.byType(FilledButton)).height,
        greaterThanOrEqualTo(48),
        reason: 'Like button',
      );
    });
  });
}

class _FakeReceivedLikesNotifier extends ReceivedLikesNotifier {
  _FakeReceivedLikesNotifier(ReceivedLike like) : super(MatchRepository()) {
    state = ReceivedLikesState(items: [like], reachedEnd: true);
  }

  @override
  Future<void> load() async {}
}
