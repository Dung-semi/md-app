import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/strings.dart';
import 'auth_repository.dart';
import 'post_repository.dart';

class Conversation {
  const Conversation({
    required this.userId,
    required this.username,
    required this.unreadCount,
    required this.isFriend,
    this.displayName,
    this.lastBody,
    this.lastAt,
    this.lastFromMe = false,
  });

  final String userId;
  final String username;
  final String? displayName;
  final String? lastBody;
  final DateTime? lastAt;
  final bool lastFromMe;
  final int unreadCount;
  final bool isFriend;

  String get shownName =>
      (displayName != null && displayName!.trim().isNotEmpty)
      ? displayName!.trim()
      : username;

  String get initial =>
      String.fromCharCode(shownName.runes.first).toUpperCase();

  factory Conversation.fromMap(Map m) => Conversation(
    userId: m['user_id'] as String,
    username: m['username'] as String,
    displayName: m['display_name'] as String?,
    lastBody: m['last_body'] as String?,
    lastAt: m['last_at'] == null
        ? null
        : DateTime.parse(m['last_at'] as String),
    lastFromMe: (m['last_from_me'] as bool?) ?? false,
    unreadCount: (m['unread_count'] as num?)?.toInt() ?? 0,
    isFriend: (m['is_friend'] as bool?) ?? false,
  );
}

class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.fromMe,
    required this.body,
    required this.createdAt,
    this.pending = false,
  });

  final String id;
  final bool fromMe;
  final String body;
  final DateTime createdAt;

  /// Shown before the server confirms it.
  final bool pending;

  factory ChatMessage.fromMap(Map m) => ChatMessage(
    id: m['id'] as String,
    fromMe: m['from_me'] as bool,
    body: m['body'] as String,
    createdAt: DateTime.parse(m['created_at'] as String),
  );
}

/// A new message someone sent me (from Realtime).
class IncomingMessage {
  const IncomingMessage({required this.senderId, required this.message});
  final String senderId;
  final ChatMessage message;
}

/// Newest first, no duplicate ids. Pure: unit-tested.
List<ChatMessage> mergeMessages(List<ChatMessage> a, Iterable<ChatMessage> b) {
  final byId = <String, ChatMessage>{for (final m in a) m.id: m};
  for (final m in b) {
    byId[m.id] = m;
  }
  final list = byId.values.toList()
    ..sort((x, y) => y.createdAt.compareTo(x.createdAt));
  return list;
}

class MessageRepository {
  MessageRepository(this._client);
  final SupabaseClient _client;

  static const pageSize = 30;

  String? get myId => _client.auth.currentUser?.id;

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<List<Conversation>> conversations() => _run(() async {
    final rows = await _client.rpc('get_conversations');
    return [for (final r in rows as List) Conversation.fromMap(r as Map)];
  });

  Future<List<ChatMessage>> messages(String other, {DateTime? before}) =>
      _run(() async {
        final rows = await _client.rpc(
          'get_messages',
          params: {
            'p_other': other,
            'p_before': before?.toUtc().toIso8601String(),
            'p_max': pageSize,
          },
        );
        return [for (final r in rows as List) ChatMessage.fromMap(r as Map)];
      });

  Future<ChatMessage> send(String to, String body) => _run(() async {
    final rows = await _client.rpc(
      'send_message',
      params: {'p_to': to, 'p_body': body},
    );
    final r = (rows as List).first as Map;
    return ChatMessage(
      id: r['id'] as String,
      fromMe: true,
      body: body.trim(),
      createdAt: DateTime.parse(r['created_at'] as String),
    );
  });

  Future<void> markRead(String other) =>
      _run(() => _client.rpc('mark_read', params: {'p_other': other}));

  /// Realtime: new rows where I am the recipient (RLS also enforces this).
  RealtimeChannel subscribeIncoming(void Function(IncomingMessage) onMessage) {
    final uid = myId;
    return _client
        .channel('inbox:$uid')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'recipient_id',
            value: uid,
          ),
          callback: (p) {
            final r = p.newRecord;
            if (r['recipient_id'] != uid) return;
            onMessage(
              IncomingMessage(
                senderId: r['sender_id'] as String,
                message: ChatMessage(
                  id: r['id'] as String,
                  fromMe: false,
                  body: r['body'] as String,
                  createdAt: DateTime.parse(r['created_at'] as String),
                ),
              ),
            );
          },
        )
        .subscribe();
  }

  Future<void> unsubscribe(RealtimeChannel ch) => _client.removeChannel(ch);

  static AppException mapError(Object e) {
    final msg = e.toString();
    const codes = {
      'not_friends': S.errNotFriends,
      'invalid_message': S.errInvalidMessage,
      'daily_message_limit': S.errDailyMessageLimit,
      'cannot_message_self': S.errNotFriends,
    };
    for (final c in codes.entries) {
      if (msg.contains(c.key)) return AppException(c.value);
    }
    return PostRepository.mapError(e);
  }
}
