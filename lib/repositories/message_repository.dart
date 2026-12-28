import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/models.dart';

/// Chronological ordering key for chat messages: server timestamp first,
/// message id as the stable tie-breaker for equal timestamps.
int compareChatMessages(ChatMessage a, ChatMessage b) {
  final byTime = a.timestamp.compareTo(b.timestamp);
  if (byTime != 0) return byTime;
  return a.id.compareTo(b.id);
}

/// Merges [incoming] into [base] keyed by message id (incoming wins, so
/// Realtime UPDATEs replace stale copies), returning a new list sorted by
/// [compareChatMessages]. Pure function — unit-tested without a backend.
List<ChatMessage> mergeChatMessages(
  List<ChatMessage> base,
  List<ChatMessage> incoming,
) {
  final byId = <String, ChatMessage>{for (final m in base) m.id: m};
  for (final m in incoming) {
    byId[m.id] = m;
  }
  final merged = byId.values.toList()..sort(compareChatMessages);
  return merged;
}

/// The oldest message in an already-merged list, used as the pagination
/// cursor. Returns null for an empty list.
ChatMessage? oldestChatMessage(List<ChatMessage> messages) {
  if (messages.isEmpty) return null;
  var oldest = messages.first;
  for (final m in messages) {
    if (compareChatMessages(m, oldest) < 0) oldest = m;
  }
  return oldest;
}

/// Maps a `messages` row (REST or Realtime payload) to a [ChatMessage].
/// Tolerates missing/null optional columns, matching the previous inline
/// mappings in this file.
ChatMessage chatMessageFromRow(Map<String, dynamic> row) {
  final createdAt = row['created_at']?.toString() ?? '';
  return ChatMessage(
    id: row['id']?.toString() ?? '',
    senderId: row['sender_id']?.toString() ?? '',
    text: row['text']?.toString() ?? '',
    timestamp: DateTime.tryParse(createdAt)?.millisecondsSinceEpoch ?? 0,
    translatedText: row['translated_text']?.toString(),
    isTranslated: row['is_translated'] == true,
    isRead: row['is_read'] == true,
    riskFlags: ((row['risk_flags'] as List?) ?? const [])
        .whereType<String>()
        .toList(),
  );
}

class MessageRepository {
  SupabaseClient? get _client => SupabaseConfig.client;

  /// Messages fetched per page, in both directions (initial window and
  /// "load older" steps). Keeps memory bounded for long conversations.
  static const int messagePageSize = 50;

  static int _channelCounter = 0;

  /// Latest page of messages for [matchId] in chronological (ascending)
  /// order. Retained for existing callers/tests; now bounded to
  /// [messagePageSize] instead of loading the whole history. Returns an
  /// empty list when there is no conversation (including when RLS hides it
  /// from a non-participant, which the staging MSG-04 test relies on).
  Future<List<ChatMessage>> loadMessages(String matchId) {
    return loadMessagesPage(matchId);
  }

  /// Cursor-paginated message fetch.
  ///
  /// Without a cursor this returns the most recent [limit] messages in
  /// ascending chronological order. With a cursor (`beforeTimestampMs` +
  /// `beforeId`, taken from the oldest currently displayed message) it
  /// returns the [limit] messages immediately older than the cursor,
  /// still ascending. The `(created_at, id)` tuple filter makes the
  /// cursor stable even when several messages share a timestamp.
  ///
  /// A short page (fewer than [limit] rows) means the start of the
  /// conversation has been reached.
  Future<List<ChatMessage>> loadMessagesPage(
    String matchId, {
    int limit = messagePageSize,
    int? beforeTimestampMs,
    String? beforeId,
  }) async {
    final client = _client;
    if (client == null) return const [];

    try {
      final conversation = await client
          .from('conversations')
          .select('id')
          .eq('match_id', matchId)
          .maybeSingle();
      if (conversation == null) return const [];

      var query = client
          .from('messages')
          .select()
          .eq('conversation_id', conversation['id']);

      if (beforeTimestampMs != null) {
        final iso = DateTime.fromMillisecondsSinceEpoch(
          beforeTimestampMs,
          isUtc: true,
        ).toIso8601String();
        if (beforeId != null && beforeId.isNotEmpty) {
          // beforeId is interpolated into a PostgREST .or() filter string:
          // accept only a bare UUID so a crafted cursor cannot break out of
          // the quoted value and rewrite the filter.
          if (!RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
          ).hasMatch(beforeId)) {
            throw ArgumentError.value(
              beforeId,
              'beforeId',
              'Invalid message cursor.',
            );
          }
          query = query.or(
            'created_at.lt."$iso",'
            'and(created_at.eq."$iso",id.lt."$beforeId")',
          );
        } else {
          query = query.or('created_at.lt."$iso"');
        }
      }

      final rows = await query
          .order('created_at', ascending: false)
          .order('id', ascending: false)
          .limit(limit);

      final newestFirst = (rows as List)
          .map(
            (row) => chatMessageFromRow(Map<String, dynamic>.from(row as Map)),
          )
          .toList();
      return newestFirst.reversed.toList();
    } catch (_) {
      return const [];
    }
  }

  /// Maximum accepted message length; kept in step with the composer cap.
  static const int maxMessageLength = 2000;

  Future<ChatMessage> sendMessage(String matchId, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(text, 'text', 'Message must not be empty.');
    }
    if (trimmed.length > maxMessageLength) {
      throw ArgumentError.value(
        text,
        'text',
        'Message is too long (max $maxMessageLength characters).',
      );
    }
    final client = _client;

    // No backend: fail loudly instead of fabricating a local `msg_...`
    // success the other participant will never receive.
    if (client == null) {
      throw StateError(SupabaseConfig.configError);
    }
    final userId = SupabaseConfig.currentUserId;
    final authId = client.auth.currentUser?.id;
    if (authId == null || userId != authId) {
      throw StateError('You are not signed in, so the message was not sent.');
    }

    final conversation = await client
        .from('conversations')
        .select()
        .eq('match_id', matchId)
        .maybeSingle();

    String conversationId;
    if (conversation != null) {
      conversationId = conversation['id'];
    } else {
      final newConv = await client
          .from('conversations')
          .insert({'match_id': matchId})
          .select()
          .single();
      conversationId = newConv['id'];
    }

    final message = await client
        .from('messages')
        .insert({
          'conversation_id': conversationId,
          'sender_id': authId,
          'text': trimmed,
        })
        .select()
        .single();

    return chatMessageFromRow(Map<String, dynamic>.from(message));
  }

  /// Bounded live window for a conversation.
  ///
  /// Emits the most recent [initialLimit] messages (ascending), then keeps
  /// that window current via a single Realtime channel: INSERTs are merged
  /// in, UPDATEs (translation/read flags) replace by id, DELETEs remove.
  /// Older history is NOT loaded here — callers page backwards with
  /// [loadMessagesPage] and merge with [mergeChatMessages].
  ///
  /// The previous implementation subscribed a new unbounded `messages`
  /// stream on every `conversations` emission and never cancelled any of
  /// them, leaking subscriptions and loading the full history. This
  /// version owns exactly one channel, cancels it when the last listener
  /// leaves (controller `onCancel`), and tolerates being called again
  /// after a retry.
  Stream<List<ChatMessage>> subscribeToMessages(
    String matchId, {
    int initialLimit = messagePageSize,
  }) {
    final client = _client;
    if (client == null) {
      return const Stream.empty();
    }

    var disposed = false;
    RealtimeChannel? channel;
    var window = <ChatMessage>[];
    final bufferedDuringSetup = <ChatMessage>[];

    late final StreamController<List<ChatMessage>> controller;
    controller = StreamController<List<ChatMessage>>.broadcast(
      onCancel: () async {
        disposed = true;
        final ch = channel;
        channel = null;
        if (ch != null) {
          await ch.unsubscribe();
          await client.removeChannel(ch);
        }
      },
    );

    void emit() {
      if (disposed || controller.isClosed) return;
      controller.add(List<ChatMessage>.unmodifiable(window));
    }

    Future<void> attach(String conversationId) async {
      window = await loadMessagesPage(matchId, limit: initialLimit);
      if (disposed) return;

      final suffix = '${conversationId}_${_channelCounter++}';
      final ready = Completer<void>();
      channel = client
          .channel('messages_$suffix')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'messages',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'conversation_id',
              value: conversationId,
            ),
            callback: (payload) {
              final row = payload.eventType == PostgresChangeEvent.delete
                  ? payload.oldRecord
                  : payload.newRecord;
              if (row.isEmpty) return;
              final message = chatMessageFromRow(
                Map<String, dynamic>.from(row),
              );
              if (payload.eventType == PostgresChangeEvent.delete) {
                window = window.where((m) => m.id != message.id).toList();
              } else {
                // While the initial emission is still pending, buffer
                // so nothing arriving during setup is lost or emitted
                // twice.
                window = mergeChatMessages(window, [message]);
                if (!ready.isCompleted) {
                  bufferedDuringSetup.add(message);
                  return;
                }
              }
              emit();
            },
          )
          .subscribe((status, _) {
            if (status == RealtimeSubscribeStatus.subscribed &&
                !ready.isCompleted) {
              ready.complete();
            }
          });

      // Wait (briefly) for the subscription to be live before the first
      // emission, mirroring the previous nested-listen latency: callers
      // awaiting the first event get a complete window, and inserts that
      // race setup are merged into it instead of being missed.
      try {
        await ready.future.timeout(const Duration(seconds: 10));
      } catch (_) {
        // Subscription may still come up later via the channel; emitting
        // the loaded page is better than emitting nothing.
      }
      if (disposed) return;
      window = mergeChatMessages(window, bufferedDuringSetup);
      emit();
    }

    Future<void> start() async {
      final conversation = await client
          .from('conversations')
          .select('id')
          .eq('match_id', matchId)
          .maybeSingle();
      if (disposed) return;

      if (conversation != null) {
        await attach(conversation['id'].toString());
        return;
      }

      // No conversation row yet (no messages exchanged): emit empty now and
      // attach when the first row appears (e.g. the other participant sends
      // first, creating it via sendMessage).
      emit();
      final suffix = '${matchId}_${_channelCounter++}';
      channel = client
          .channel('conv_watch_$suffix')
          .onPostgresChanges(
            event: PostgresChangeEvent.insert,
            schema: 'public',
            table: 'conversations',
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: 'match_id',
              value: matchId,
            ),
            callback: (payload) {
              final id = payload.newRecord['id']?.toString();
              if (id == null || id.isEmpty || disposed) return;
              final watch = channel;
              channel = null;
              if (watch != null) {
                unawaited(
                  watch.unsubscribe().then((_) => client.removeChannel(watch)),
                );
              }
              unawaited(attach(id));
            },
          )
          .subscribe();
    }

    unawaited(start());
    return controller.stream;
  }

  Future<void> translateMessage(String matchId, String messageId) async {
    final client = _client;

    if (client == null) return;

    try {
      await client.functions.invoke(
        'translate-message',
        body: {'messageId': messageId},
      );
    } catch (e) {
      // ignore
    }
  }

  Future<void> markMessagesAsRead(String matchId) async {
    final client = _client;
    if (client == null) return;
    try {
      final conversation = await client
          .from('conversations')
          .select()
          .eq('match_id', matchId)
          .maybeSingle();
      if (conversation != null) {
        final userId = SupabaseConfig.currentUserId;
        await client
            .from('conversation_members')
            .update({'last_read_at': DateTime.now().toIso8601String()})
            .eq('conversation_id', conversation['id'])
            .eq('user_id', userId);
      }
    } catch (e) {
      // ignore
    }
  }
}
