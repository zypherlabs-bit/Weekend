import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/models.dart';
import '../../config/supabase_config.dart';
import '../../providers/weekend_provider.dart';
import '../../repositories/match_repository.dart';
import '../../repositories/message_repository.dart';
import '../../repositories/privacy_repository.dart';
import '../../widgets/date_ideas_widget.dart';
import '../../widgets/icebreaker_widget.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/molecules/chat_message_bubble.dart';
import '../../core/widgets/molecules/chat_composer.dart';
import '../../widgets/weekend_empty_state.dart';
import '../../widgets/weekend_states.dart';

class ChatScreen extends ConsumerStatefulWidget {
  final MatchItem match;

  const ChatScreen({super.key, required this.match});

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  Stream<List<ChatMessage>>? _messagesStream;

  /// Older pages fetched on demand (cursor pagination). The live stream
  /// only carries the most recent window; these pages are merged in front
  /// of it so re-emissions never drop history the user already loaded.
  List<ChatMessage> _olderMessages = const [];
  List<ChatMessage> _lastWindow = const [];
  bool _loadingOlder = false;
  bool _hasOlder = true;

  final MessageRepository _messageRepository = MessageRepository();
  final MatchRepository _matchRepository = MatchRepository();
  final PrivacyRepository _privacyRepository = PrivacyRepository();

  /// The OTHER member's away note, conversation-scoped. Seeded from
  /// `get_matches_for_user` (via `MatchItem.awayMessage`) and refreshed once
  /// from `get_conversation_away_note` on entry, so it reflects the current
  /// server state rather than the last matches fetch.
  String _awayNote = '';

  /// The match's initiation-window deadline in epoch millis (0 = none/known).
  /// Only ever advanced by the server's `extend_match` response.
  int _windowEndsAtMs = 0;

  bool _windowActionInFlight = false;

  @override
  void initState() {
    super.initState();
    _messagesStream = _messageRepository.subscribeToMessages(widget.match.id);
    _awayNote = widget.match.awayMessage;
    _windowEndsAtMs = widget.match.windowEndsAtMs;
    _refreshAwayNote();
    _scrollToBottom();
    _scrollController.addListener(_onScrollNearTop);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScrollNearTop);
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScrollNearTop() {
    if (!_scrollController.hasClients || _loadingOlder || !_hasOlder) return;
    final position = _scrollController.position;
    if (position.pixels <= position.minScrollExtent + 240) {
      unawaited(_loadOlderMessages());
    }
  }

  /// Fetches the page immediately older than everything displayed and
  /// prepends it, preserving the reading offset so the viewport does not
  /// jump. Messages arriving over Realtime during the fetch are merged by
  /// id, so nothing is duplicated or lost.
  Future<void> _loadOlderMessages() async {
    if (_loadingOlder || !_hasOlder) return;
    final displayed = mergeChatMessages(_olderMessages, _lastWindow);
    final cursor = oldestChatMessage(displayed);
    if (cursor == null) {
      setState(() => _hasOlder = false);
      return;
    }
    final position = _scrollController.hasClients
        ? _scrollController.position
        : null;
    final beforeExtent = position?.maxScrollExtent;
    final beforePixels = position?.pixels;
    setState(() => _loadingOlder = true);
    final page = await _messageRepository.loadMessagesPage(
      widget.match.id,
      beforeTimestampMs: cursor.timestamp,
      beforeId: cursor.id,
    );
    if (!mounted) return;
    setState(() {
      _loadingOlder = false;
      if (page.length < MessageRepository.messagePageSize) {
        _hasOlder = false;
      }
      if (page.isNotEmpty) {
        _olderMessages = mergeChatMessages(_olderMessages, page);
      }
    });
    if (position != null &&
        beforeExtent != null &&
        beforePixels != null &&
        _scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!_scrollController.hasClients) return;
        final pos = _scrollController.position;
        final delta = pos.maxScrollExtent - beforeExtent;
        if (delta > 0) {
          pos.jumpTo(
            (beforePixels + delta).clamp(
              pos.minScrollExtent,
              pos.maxScrollExtent,
            ),
          );
        }
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendMessage() async {
    if (_messageController.text.trim().isEmpty) return;
    final text = _messageController.text.trim();
    _messageController.clear();
    _scrollToBottom();
    try {
      // Persisted via the provider; the persisted row is delivered to both
      // participants through the Realtime subscription — no local echo.
      await ref
          .read(weekendProvider.notifier)
          .sendMessage(widget.match.id, text);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Message failed to send. Check your connection.'),
            backgroundColor: AppColors.errorRed,
          ),
        );
      }
      // Restore the text so the user can retry without retyping.
      if (mounted) setState(() => _messageController.text = text);
    }
  }

  /// A relative label for the last message, derived from real database data.
  /// Returns an explicit "unknown" rather than inventing a recency.
  String _lastSeenLabel(MatchItem match) {
    final value = match.lastMessageTime.trim();
    if (value.isEmpty) return 'unknown';
    if (value == 'No messages yet') return value;
    return value;
  }

  void _notify(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppColors.errorRed : AppColors.successGreen,
        duration: Duration(seconds: isError ? 5 : 3),
      ),
    );
  }

  Future<void> _refreshAwayNote() async {
    // No conversation row exists yet server-side, so there is no member pair
    // to read an away note for — the seeded value stays as-is.
    final conversationId = widget.match.conversationId;
    if (conversationId.isEmpty) return;
    final result = await _privacyRepository.fetchConversationAwayNote(
      conversationId,
    );
    if (!mounted || result == null) return;
    final note = result.away ? result.message : '';
    if (note == _awayNote) return;
    setState(() => _awayNote = note);
  }

  /// Display status derived from the server's `initiation_status` and the
  /// server-provided deadline. `active` and `no_window` (and blank values
  /// from an older backend) mean no action bar, and once messages exist the
  /// window is settled server-side.
  String _effectiveInitiationStatus({required bool conversationStarted}) {
    final status = widget.match.initiationStatus;
    if (conversationStarted && status != 'expired') return '';
    if (conversationStarted) return 'expired';
    switch (status) {
      case 'awaiting_you':
      case 'awaiting_them':
        // The local clock can read the window as expired slightly before the
        // server does; display-only, enforcement stays server-side.
        if (_windowEndsAtMs > 0 &&
            DateTime.now().millisecondsSinceEpoch >= _windowEndsAtMs) {
          return 'expired';
        }
        return status;
      case 'expired':
        return 'expired';
      default:
        return '';
    }
  }

  String _countdownSuffix() {
    if (_windowEndsAtMs == 0) return '';
    final remaining = _windowEndsAtMs - DateTime.now().millisecondsSinceEpoch;
    if (remaining <= 0) return '';
    final hours = remaining ~/ 3600000;
    final minutes = (remaining % 3600000) ~/ 60000;
    if (hours > 0) return ' · ${hours}h ${minutes}m left';
    return ' · ${minutes}m left';
  }

  /// Server-verified extension: only advances to the deadline `extend_match`
  /// reports and never fabricates one on failure.
  Future<void> _extendWindow() async {
    if (_windowActionInFlight) return;
    setState(() => _windowActionInFlight = true);
    final deadline = await _matchRepository.extendMatch(widget.match.id);
    if (!mounted) return;
    setState(() {
      _windowActionInFlight = false;
      if (deadline > 0) _windowEndsAtMs = deadline;
    });
    if (deadline > 0) {
      _notify('Window extended — the new deadline was set by the server.');
    } else {
      _notify(
        'Could not extend the window. It may have already been extended.',
        isError: true,
      );
    }
  }

  /// Rematch path: another like from this user while the partner's like is
  /// outstanding re-opens a fresh window via `check_mutual_like` (at most
  /// one rematch per 7 days, enforced server-side).
  Future<void> _rematch() async {
    if (_windowActionInFlight) return;
    final me = SupabaseConfig.currentUserId;
    if (me.isEmpty) return;
    setState(() => _windowActionInFlight = true);
    final outcome = await _matchRepository.recordLike(me, widget.match.user.id);
    if (!mounted) return;
    setState(() => _windowActionInFlight = false);
    switch (outcome) {
      case LikeOutcome.matched:
        _notify('Rematched — a fresh 24-hour opening window is live.');
        break;
      case LikeOutcome.recorded:
        _notify('Like re-sent. The window reopens if they still like you.');
        break;
      case LikeOutcome.failed:
        _notify('Rematch failed. Please try again.', isError: true);
        break;
    }
  }

  Widget _lifecycleArea(List<ChatMessage> messages) {
    final banners = <Widget>[];
    if (_awayNote.isNotEmpty) banners.add(_awayBanner());
    final status = _effectiveInitiationStatus(
      conversationStarted: messages.isNotEmpty,
    );
    if (status == 'awaiting_you') {
      banners.add(
        _windowBar(
          'It’s your move — send the first message',
          _countdownSuffix(),
          icon: Icons.edit_rounded,
        ),
      );
    } else if (status == 'awaiting_them') {
      banners.add(
        _windowBar(
          'Waiting for ${widget.match.user.name} to send the first message',
          _countdownSuffix(),
          icon: Icons.hourglass_top_rounded,
        ),
      );
    } else if (status == 'expired') {
      banners.add(_expiredBar());
    }
    if (banners.isEmpty) return const SizedBox.shrink();
    return Column(children: banners);
  }

  /// Explicit older-history affordance. Auto-loads when the list is
  /// scrolled to the top; the button keeps the same action reachable for
  /// keyboard/switch users who never scroll.
  Widget _olderMessagesBar() {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: _loadingOlder ? 'Loading older messages' : 'Load older messages',
      child: InkWell(
        onTap: _loadingOlder ? null : () => unawaited(_loadOlderMessages()),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _loadingOlder
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  'Load older messages',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _awayBanner() {
    final theme = Theme.of(context);
    return Semantics(
      label: '${widget.match.user.name} is away. Note: $_awayNote',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        color: AppColors.warningAmber.withValues(alpha: 0.12),
        child: Row(
          children: [
            const Icon(
              Icons.do_not_disturb_on_rounded,
              color: AppColors.warningAmber,
              size: 16,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${widget.match.user.name} is away: “$_awayNote”',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: theme.brightness == Brightness.dark
                      ? AppColors.warningAmber
                      : AppColors.warningAmber.withValues(alpha: 0.9),
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _windowBar(String label, String suffix, {IconData? icon}) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.colorScheme.surfaceContainerHigh,
      child: Row(
        children: [
          Icon(icon ?? Icons.hourglass_top_rounded, color: secondary, size: 16),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label + suffix,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: secondary, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: _windowActionInFlight ? null : _extendWindow,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: _windowActionInFlight
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Extend +24h'),
          ),
        ],
      ),
    );
  }

  Widget _expiredBar() {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: theme.colorScheme.errorContainer.withValues(alpha: 0.55),
      child: Row(
        children: [
          Icon(
            Icons.timer_off_rounded,
            color: theme.colorScheme.error,
            size: 16,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'The first-message window expired',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: theme.colorScheme.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          TextButton(
            onPressed: _windowActionInFlight ? null : _rematch,
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            child: _windowActionInFlight
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Rematch'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(weekendProvider);
    final theme = Theme.of(context);

    // Message ownership must come from the auth session. `state.currentUser.id`
    // is the 'me' placeholder until the profile load resolves, which would
    // render every bubble on the wrong side.
    final authId = SupabaseConfig.client?.auth.currentUser?.id;
    final currentUserId =
        (authId != null &&
            authId.isNotEmpty &&
            authId != 'unauthenticated' &&
            authId != 'me')
        ? authId
        : state.currentUser.id;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back_rounded),
        ),
        title: Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
              backgroundImage: widget.match.user.photos.isEmpty
                  ? null
                  : CachedNetworkImageProvider(widget.match.user.photos.first),
              child: widget.match.user.photos.isEmpty
                  ? Icon(
                      Icons.person_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    )
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.match.user.name,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: theme.colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  // No presence source exists in the backend, so no
                  // fabricated "Online now" label or green dot is shown. The
                  // only real activity timestamp available is the last
                  // message, so it is labelled as exactly that.
                  Text(
                    'Last message: ${_lastSeenLabel(widget.match)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          DateIdeasButton(
            partnerInterests: widget.match.user.interests,
            city: state.currentUser.city.isNotEmpty
                ? state.currentUser.city
                : widget.match.user.city,
          ),
          IcebreakerButton(match: widget.match, currentUser: state.currentUser),
          PopupMenuButton(
            icon: const Icon(Icons.more_vert_rounded),
            color: theme.colorScheme.surfaceContainerHigh,
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'block', child: Text('Block User')),
              const PopupMenuItem(
                value: 'report',
                child: Text(
                  'Report Profile',
                  style: TextStyle(color: AppColors.errorRed),
                ),
              ),
            ],
            onSelected: (value) async {
              final otherId = widget.match.user.id;
              final navigator = Navigator.of(context);
              try {
                switch (value) {
                  case 'block':
                    await ref.read(weekendProvider.notifier).blockUser(otherId);
                    if (mounted) _notify('User blocked.');
                    break;
                  case 'report':
                    await ref
                        .read(weekendProvider.notifier)
                        .reportUser(otherId, 'Inappropriate behavior');
                    if (mounted) _notify('Report submitted.');
                    break;
                }
              } catch (e) {
                // The write is no longer swallowed upstream, so a rejected
                // block/report is reported instead of looking successful.
                if (mounted) {
                  _notify(
                    'Could not save that action. Please try again.',
                    isError: true,
                  );
                }
              }
              if (navigator.canPop()) navigator.pop();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _messagesStream,
              builder: (context, snapshot) {
                // F-004/F-008: stream failures and the initial wait were
                // previously rendered as a blank, empty conversation.
                if (snapshot.hasError && !snapshot.hasData) {
                  return WeekendErrorState(
                    message:
                        'Messages could not be loaded. Check your connection.',
                    onRetry: () => setState(
                      () => _messagesStream = _messageRepository
                          .subscribeToMessages(widget.match.id),
                    ),
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const WeekendLoadingState(
                    message: 'Loading messages…',
                  );
                }
                final window = snapshot.data ?? const <ChatMessage>[];
                _lastWindow = window;
                final messages = mergeChatMessages(_olderMessages, window);
                // Only offer pagination when the live window is a full
                // page (history may extend beyond it) or older pages were
                // already loaded. A short first window means the whole
                // conversation is on screen — no dead-end button.
                final showOlderBar =
                    messages.isNotEmpty &&
                    _hasOlder &&
                    (window.length >= MessageRepository.messagePageSize ||
                        _olderMessages.isNotEmpty);
                return Column(
                  children: [
                    _lifecycleArea(messages),
                    if (showOlderBar) _olderMessagesBar(),
                    Expanded(
                      child: messages.isEmpty
                          ? WeekendEmptyState(
                              icon: Icons.chat_bubble_outline_rounded,
                              title: 'No messages yet',
                              subtitle:
                                  'Say hello to ${widget.match.user.name}.',
                            )
                          : ListView.builder(
                              controller: _scrollController,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                              itemCount: messages.length,
                              itemBuilder: (context, index) {
                                final message = messages[index];
                                final isMe = message.senderId == currentUserId;
                                return ChatMessageBubble(
                                  message: message,
                                  isOutgoing: isMe,
                                  senderName: widget.match.user.name,
                                  senderAvatarUrl:
                                      widget.match.user.photos.isEmpty
                                      ? null
                                      : widget.match.user.photos.first,
                                  onTranslate: () async {
                                    await _messageRepository.translateMessage(
                                      widget.match.id,
                                      message.id,
                                    );
                                    if (mounted) setState(() {});
                                  },
                                );
                              },
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
          ChatComposer(
            controller: _messageController,
            onSend: _sendMessage,
            enabled: SupabaseConfig.isConfigured,
            hintText: SupabaseConfig.isConfigured
                ? 'Type a message...'
                : 'Connect a backend to enable messaging',
          ),
        ],
      ),
    );
  }
}
