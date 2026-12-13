import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:weekend/features/chat/chat_screen.dart';
import 'package:weekend/models/models.dart';

void main() {
  final testMatch = MatchItem(
    id: 'match_1',
    user: UserProfile(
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
    ),
    lastMessage: 'Hey there!',
    lastMessageTime: 'Just now',
    unreadCount: 1,
    conversationId: 'conv_1',
  );

  group('ChatScreen', () {
    testWidgets('renders the match name and message input', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: ChatScreen(match: testMatch)),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Jordan'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.byIcon(Icons.send_rounded), findsOneWidget);
    });

    testWidgets('shows the last message time in the app bar', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: ChatScreen(match: testMatch)),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Last message: Just now'), findsOneWidget);
    });

    testWidgets('sends a message when the send button is tapped', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: ChatScreen(match: testMatch)),
        ),
      );

      await tester.pumpAndSettle();

      // Type a message and send.
      await tester.enterText(find.byType(TextField), 'Hello!');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump();

      // Text field should be cleared after sending.
      expect(find.text('Hello!'), findsNothing);
    });
  });
}
