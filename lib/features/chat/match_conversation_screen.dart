import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models/models.dart';
import '../../providers/weekend_provider.dart';
import '../../widgets/weekend_empty_state.dart';
import '../../widgets/weekend_states.dart';
import 'chat_screen.dart';

/// Resolves a match id to its conversation and hands off to [ChatScreen].
///
/// `ChatScreen` takes a fully-populated `MatchItem`, but every entry point into
/// a conversation (a notification deep link, a shared link, a cold-start route)
/// only has an id. This screen bridges the two, and is the reason
/// `/chat/:matchId` can be a real route rather than a stub.
///
/// The match is looked up from already-loaded state rather than re-fetched on
/// the common path: the matches list is loaded when home initialises. On a
/// cold deep link the list may not have loaded yet, so this screen kicks off
/// `loadMatches` itself when it is empty and not already loading (F-008).
/// Loading, failure, and genuinely-gone are then three distinct, labelled
/// states instead of an endless spinner for the first two.
class MatchConversationScreen extends ConsumerStatefulWidget {
  final String matchId;

  const MatchConversationScreen({super.key, required this.matchId});

  @override
  ConsumerState<MatchConversationScreen> createState() =>
      _MatchConversationScreenState();
}

class _MatchConversationScreenState
    extends ConsumerState<MatchConversationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(weekendProvider);
      if (state.matches.isEmpty && !state.isLoadingMatches) {
        ref.read(weekendProvider.notifier).loadMatches();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Select only the fields this screen renders (Phase F: avoid rebuilds
    // on unrelated weekendProvider changes such as deck swipes).
    final (matches, isLoadingMatches, matchesError) = ref.watch(
      weekendProvider.select(
        (s) => (s.matches, s.isLoadingMatches, s.matchesError),
      ),
    );

    MatchItem? match;
    for (final m in matches) {
      if (m.id == widget.matchId) {
        match = m;
        break;
      }
    }

    final found = match;
    if (found != null) {
      return ChatScreen(match: found);
    }

    if (isLoadingMatches) {
      return const Scaffold(
        appBar: null,
        body: WeekendLoadingState(message: 'Loading conversation…'),
      );
    }

    if (matchesError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Conversation')),
        body: WeekendErrorState(
          message: matchesError,
          onRetry: () => ref.read(weekendProvider.notifier).loadMatches(),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Conversation')),
      body: WeekendEmptyState(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'Conversation unavailable',
        subtitle:
            'This conversation is no longer available. It may have been ended '
            'by either person.',
        actionLabel: 'Back to matches',
        onAction: () {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        },
      ),
    );
  }
}
