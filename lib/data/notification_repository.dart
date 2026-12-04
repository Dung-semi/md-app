import 'package:supabase_flutter/supabase_flutter.dart';

import 'post_repository.dart';

enum NotificationType { comment, friendRequest, friendAccepted, unknown }

NotificationType parseNotificationType(String? s) => switch (s) {
  'comment' => NotificationType.comment,
  'friend_request' => NotificationType.friendRequest,
  'friend_accepted' => NotificationType.friendAccepted,
  _ => NotificationType.unknown,
};

/// One row in the 🔔 list (SPEC 6.10).
class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.refId,
    required this.createdAt,
    this.actorId,
    this.actorUsername,
    this.actorDisplayName,
    this.placeLabel,
    this.readAt,
  });

  final String id;
  final NotificationType type;
  final String refId;
  final String? actorId;
  final String? actorUsername;
  final String? actorDisplayName;
  final String? placeLabel;
  final DateTime createdAt;
  final DateTime? readAt;

  bool get unread => readAt == null;

  String get actorName {
    final d = actorDisplayName?.trim() ?? '';
    if (d.isNotEmpty) return d;
    return actorUsername ?? 'Ai đó';
  }

  /// Text after the actor's name.
  String get action => switch (type) {
    NotificationType.comment =>
      placeLabel == null || placeLabel!.isEmpty
          ? ' đã bình luận ảnh của bạn'
          : ' đã bình luận ảnh của bạn ở $placeLabel',
    NotificationType.friendRequest => ' đã gửi lời mời kết bạn',
    NotificationType.friendAccepted => ' đã chấp nhận lời mời kết bạn',
    NotificationType.unknown => '',
  };

  /// Same "type" names as the push payload, so one router handles both.
  String get pushType => switch (type) {
    NotificationType.comment => 'comment',
    NotificationType.friendRequest => 'friend_request',
    NotificationType.friendAccepted => 'friend_accepted',
    NotificationType.unknown => '',
  };

  factory AppNotification.fromMap(Map m) => AppNotification(
    id: m['id'] as String,
    type: parseNotificationType(m['type'] as String?),
    refId: m['ref_id'] as String,
    actorId: m['actor_id'] as String?,
    actorUsername: m['actor_username'] as String?,
    actorDisplayName: m['actor_display_name'] as String?,
    placeLabel: m['place_label'] as String?,
    createdAt: DateTime.parse(m['created_at'] as String),
    readAt: m['read_at'] == null
        ? null
        : DateTime.parse(m['read_at'] as String),
  );
}

class NotificationRepository {
  NotificationRepository(this._client);
  final SupabaseClient _client;

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw PostRepository.mapError(e);
    }
  }

  Future<List<AppNotification>> list() => _run(() async {
    final rows = await _client.rpc('get_notifications');
    return [for (final r in rows as List) AppNotification.fromMap(r as Map)];
  });

  Future<void> markAllRead() =>
      _run(() => _client.rpc('mark_notifications_read'));

  Future<void> registerToken(String token) => _run(
    () => _client.rpc('register_device_token', params: {'p_token': token}),
  );

  Future<void> removeToken(String token) => _run(
    () => _client.rpc('remove_device_token', params: {'p_token': token}),
  );
}
