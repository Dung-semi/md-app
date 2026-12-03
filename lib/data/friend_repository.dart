import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/strings.dart';
import 'auth_repository.dart';
import 'post_repository.dart';

/// How the signed-in user relates to someone else (from the server).
enum Relation { self, friends, outgoing, incoming, none }

Relation parseRelation(String? s) => switch (s) {
  'self' => Relation.self,
  'friends' => Relation.friends,
  'outgoing' => Relation.outgoing,
  'incoming' => Relation.incoming,
  _ => Relation.none,
};

class UserSummary {
  const UserSummary({
    required this.id,
    required this.username,
    required this.relation,
    this.displayName,
  });

  final String id;
  final String username;
  final String? displayName;
  final Relation relation;

  String get shownName =>
      (displayName != null && displayName!.trim().isNotEmpty)
      ? displayName!.trim()
      : username;

  String get initial =>
      String.fromCharCode(shownName.runes.first).toUpperCase();

  UserSummary withRelation(Relation r) => UserSummary(
    id: id,
    username: username,
    displayName: displayName,
    relation: r,
  );

  factory UserSummary.fromMap(Map m, {Relation? relation}) => UserSummary(
    id: m['id'] as String,
    username: m['username'] as String,
    displayName: m['display_name'] as String?,
    relation: relation ?? parseRelation(m['relation'] as String?),
  );
}

class FriendRequest {
  const FriendRequest({
    required this.user,
    required this.incoming,
    required this.createdAt,
  });
  final UserSummary user;
  final bool incoming;
  final DateTime createdAt;
}

/// A friend's non-anonymous post (profile map + grid).
class FriendPost {
  const FriendPost({
    required this.id,
    required this.thumbPath,
    required this.placeLabel,
    required this.lat,
    required this.lng,
    required this.takenAt,
  });

  final String id;
  final String thumbPath;
  final String placeLabel;
  final double lat;
  final double lng;
  final DateTime takenAt;

  factory FriendPost.fromMap(Map m) => FriendPost(
    id: m['id'] as String,
    thumbPath: m['thumb_path'] as String,
    placeLabel: m['place_label'] as String,
    lat: (m['lat'] as num).toDouble(),
    lng: (m['lng'] as num).toDouble(),
    takenAt: DateTime.parse(m['taken_at'] as String),
  );
}

class FriendRepository {
  FriendRepository(this._client);
  final SupabaseClient _client;

  Future<T> _run<T>(Future<T> Function() f) async {
    try {
      return await f();
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<List<UserSummary>> search(String q) => _run(() async {
    final rows = await _client.rpc('search_users', params: {'p_q': q});
    return [for (final r in rows as List) UserSummary.fromMap(r as Map)];
  });

  Future<UserSummary?> profile(String userId) => _run(() async {
    final rows = await _client.rpc(
      'get_profile',
      params: {'p_user_id': userId},
    );
    final list = rows as List;
    return list.isEmpty ? null : UserSummary.fromMap(list.first as Map);
  });

  Future<Relation> send(String userId) => _run(() async {
    final r = await _client.rpc(
      'send_friend_request',
      params: {'p_user_id': userId},
    );
    return parseRelation(r as String?);
  });

  Future<Relation> respond(String userId, {required bool accept}) =>
      _run(() async {
        final r = await _client.rpc(
          'respond_friend_request',
          params: {'p_user_id': userId, 'p_accept': accept},
        );
        return parseRelation(r as String?);
      });

  /// Unfriend, or cancel a request I sent.
  Future<Relation> remove(String userId) => _run(() async {
    final r = await _client.rpc('remove_friend', params: {'p_user_id': userId});
    return parseRelation(r as String?);
  });

  Future<List<UserSummary>> friends() => _run(() async {
    final rows = await _client.rpc('get_friends');
    return [
      for (final r in rows as List)
        UserSummary.fromMap(r as Map, relation: Relation.friends),
    ];
  });

  Future<List<FriendRequest>> requests() => _run(() async {
    final rows = await _client.rpc('get_friend_requests');
    return [
      for (final r in rows as List)
        FriendRequest(
          incoming: (r as Map)['direction'] == 'incoming',
          createdAt: DateTime.parse(r['created_at'] as String),
          user: UserSummary.fromMap(
            r,
            relation: r['direction'] == 'incoming'
                ? Relation.incoming
                : Relation.outgoing,
          ),
        ),
    ];
  });

  /// Empty unless we are accepted friends (enforced by the server).
  Future<List<FriendPost>> userPosts(String userId) => _run(() async {
    final rows = await _client.rpc(
      'get_user_posts',
      params: {'p_user_id': userId},
    );
    return [for (final r in rows as List) FriendPost.fromMap(r as Map)];
  });

  Future<void> updateDisplayName(String name) => _run(() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) throw const AppException(S.errUnknown);
    final v = name.trim();
    await _client
        .from('profiles')
        .update({'display_name': v.isEmpty ? null : v})
        .eq('id', uid);
  });

  static AppException mapError(Object e) {
    final msg = e.toString();
    const codes = {
      'cannot_friend_self': S.cannotFriendSelf,
      'user_not_found': S.userNotFound,
      'request_not_found': S.requestNotFound,
      'daily_friend_limit': S.errDailyFriendLimit,
    };
    for (final c in codes.entries) {
      if (msg.contains(c.key)) return AppException(c.value);
    }
    return PostRepository.mapError(e);
  }
}
