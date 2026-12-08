import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

import 'package:weekend/core/widgets/atoms/weekend_button.dart';
import 'package:weekend/core/widgets/atoms/weekend_chip.dart';
import 'package:weekend/core/widgets/atoms/weekend_text_field.dart';
import 'package:weekend/core/widgets/atoms/weekend_avatar.dart';
import 'package:weekend/core/widgets/atoms/weekend_badge.dart';
import 'package:weekend/core/widgets/molecules/discovery_card.dart';
import 'package:weekend/core/widgets/molecules/swipe_action_bar.dart';
import 'package:weekend/core/widgets/molecules/chat_message_bubble.dart';
import 'package:weekend/core/widgets/molecules/chat_composer.dart';
import 'package:weekend/core/widgets/molecules/match_celebration.dart';
import 'package:weekend/core/widgets/molecules/filter_sheet.dart';
import 'package:weekend/core/widgets/organisms/weekend_app_shell.dart';
import 'package:weekend/core/widgets/organisms/weekend_dialog.dart';
import 'package:weekend/core/widgets/organisms/weekend_glass_sheet.dart';

void main() {
  testWidgets('WeekendButton renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekendButton(
            label: 'Test',
            onPressed: () {},
          ),
        ),
      ),
    );
    expect(find.text('Test'), findsOneWidget);
  });

  testWidgets('WeekendChip renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekendChip(
            label: 'Test',
            onTap: () {},
          ),
        ),
      ),
    );
    expect(find.text('Test'), findsOneWidget);
  });

  testWidgets('WeekendTextField renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekendTextField(
            label: 'Test',
            controller: TextEditingController(),
          ),
        ),
      ),
    );
    expect(find.text('Test'), findsOneWidget);
  });

  testWidgets('WeekendAvatar renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekendAvatar(name: 'John Doe', radius: 24),
        ),
      ),
    );
    expect(find.byType(WeekendAvatar), findsOneWidget);
  });

  testWidgets('WeekendBadge renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekendBadge.verified(),
        ),
      ),
    );
    expect(find.text('Verified'), findsOneWidget);
  });

  testWidgets('SwipeActionBar renders correctly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SwipeActionBar(
            onPass: () {},
            onLike: () {},
            onSuperLike: () {},
          ),
        ),
      ),
    );
    expect(find.byType(SwipeActionBar), findsOneWidget);
  });

  testWidgets('WeekendDialog confirmation renders', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showWeekendDialog(
              context: context,
              title: 'Test',
              content: const Text('Content'),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
              ],
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Test'), findsOneWidget);
    expect(find.text('Content'), findsOneWidget);
  });
}