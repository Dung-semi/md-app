import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../core/strings.dart';
import 'auth_repository.dart';

/// Row from get_my_posts.
class MyPost {
  const MyPost({
    required this.id,
    required this.thumbPath,
    required this.placeLabel,
    required this.takenAt,
    required this.isAnonymous,
    required this.isHidden,
  });

  final String id;
  final String thumbPath;
  final String placeLabel;
  final DateTime takenAt;
  final bool isAnonymous;
  final bool isHidden;

  /// Full image has the same random name as the thumbnail.
  String get fullPath => thumbPath.replaceFirst('thumb/', 'full/');

  factory MyPost.fromMap(Map<String, dynamic> m) => MyPost(
    id: m['id'] as String,
    thumbPath: m['thumb_path'] as String,
    placeLabel: m['place_label'] as String,
    takenAt: DateTime.parse(m['taken_at'] as String),
    isAnonymous: m['is_anonymous'] as bool,
    isHidden: m['is_hidden'] as bool,
  );
}

/// Row from get_post. Author fields are null for other people's anonymous
/// posts (enforced by the server, SPEC 9.1).
class PostDetail {
  const PostDetail({
    required this.id,
    required this.imagePath,
    required this.thumbPath,
    required this.caption,
    required this.placeLabel,
    required this.lat,
    required this.lng,
    required this.takenAt,
    required this.isAnonymous,
    required this.isMine,
    this.authorId,
    this.authorUsername,
    this.authorDisplayName,
  });

  final String id;
  final String imagePath;
  final String thumbPath;
  final String caption;
  final String placeLabel;
  final double lat;
  final double lng;
  final DateTime takenAt;
  final bool isAnonymous;
  final bool isMine;
  final String? authorId;
  final String? authorUsername;
  final String? authorDisplayName;

  String? get authorShownName =>
      (authorDisplayName != null && authorDisplayName!.trim().isNotEmpty)
      ? authorDisplayName
      : authorUsername;

  factory PostDetail.fromMap(Map<String, dynamic> m) => PostDetail(
    id: m['id'] as String,
    imagePath: m['image_path'] as String,
    thumbPath: m['thumb_path'] as String,
    caption: (m['caption'] as String?) ?? '',
    placeLabel: m['place_label'] as String,
    lat: (m['lat'] as num).toDouble(),
    lng: (m['lng'] as num).toDouble(),
    takenAt: DateTime.parse(m['taken_at'] as String),
    isAnonymous: m['is_anonymous'] as bool,
    isMine: (m['is_mine'] as bool?) ?? false,
    authorId: m['author_id'] as String?,
    authorUsername: m['author_username'] as String?,
    authorDisplayName: m['author_display_name'] as String?,
  );
}

/// Row from get_posts_in_bbox.
class MapPin {
  const MapPin({
    required this.id,
    required this.thumbPath,
    required this.lat,
    required this.lng,
    required this.takenAt,
  });

  final String id;
  final String thumbPath;
  final double lat;
  final double lng;
  final DateTime takenAt;

  factory MapPin.fromMap(Map<String, dynamic> m) => MapPin(
    id: m['id'] as String,
    thumbPath: m['thumb_path'] as String,
    lat: (m['lat'] as num).toDouble(),
    lng: (m['lng'] as num).toDouble(),
    takenAt: DateTime.parse(m['taken_at'] as String),
  );
}

/// A search result that can move the map: from MD labels or Nominatim.
class PlaceHit {
  const PlaceHit({
    required this.label,
    required this.lat,
    required this.lng,
    this.subtitle,
    this.postCount,
    this.bbox,
  });

  final String label;
  final String? subtitle;
  final double lat;
  final double lng;
  final int? postCount;

  /// [south, west, north, east] when known (Nominatim).
  final List<double>? bbox;
}

class NewPost {
  const NewPost({
    required this.full,
    required this.thumb,
    required this.caption,
    required this.placeLabel,
    required this.isAnonymous,
    required this.lat,
    required this.lng,
    required this.accuracyM,
    required this.takenAt,
  });

  final Uint8List full;
  final Uint8List thumb;
  final String caption;
  final String placeLabel;
  final bool isAnonymous;
  final double lat;
  final double lng;
  final double accuracyM;
  final DateTime takenAt;
}

class PostRepository {
  PostRepository(this._client);

  static const bucket = 'photos';
  final SupabaseClient _client;
  static const _uuid = Uuid();

  String publicUrl(String path) =>
      _client.storage.from(bucket).getPublicUrl(path);

  /// Uploads both files under random names (no user id, SPEC 8.3), then
  /// creates the row. Removes the files again if anything fails.
  Future<String> create(NewPost p) async {
    final name = _uuid.v4();
    final fullPath = 'full/$name.webp';
    final thumbPath = 'thumb/$name.webp';
    final storage = _client.storage.from(bucket);
    const opts = FileOptions(
      contentType: 'image/webp',
      upsert: false,
      cacheControl: '31536000',
    );
    final uploaded = <String>[];
    try {
      await storage.uploadBinary(fullPath, p.full, fileOptions: opts);
      uploaded.add(fullPath);
      await storage.uploadBinary(thumbPath, p.thumb, fileOptions: opts);
      uploaded.add(thumbPath);
      final id = await _client.rpc(
        'create_post',
        params: {
          'p_image_path': fullPath,
          'p_thumb_path': thumbPath,
          'p_caption': p.caption,
          'p_place_label': p.placeLabel,
          'p_is_anonymous': p.isAnonymous,
          'p_lat': p.lat,
          'p_lng': p.lng,
          'p_accuracy_m': p.accuracyM,
          'p_taken_at': p.takenAt.toUtc().toIso8601String(),
        },
      );
      return id as String;
    } catch (e) {
      if (uploaded.isNotEmpty) {
        try {
          await storage.remove(uploaded);
        } catch (_) {}
      }
      throw mapError(e);
    }
  }

  Future<List<MyPost>> myPosts({DateTime? before, int count = 60}) async {
    try {
      final rows = await _client.rpc(
        'get_my_posts',
        params: {
          'p_before': before?.toUtc().toIso8601String(),
          'p_max_count': count,
        },
      );
      return [
        for (final r in rows as List) MyPost.fromMap(r as Map<String, dynamic>),
      ];
    } catch (e) {
      throw mapError(e);
    }
  }

  /// Map pins in the visible area (no author info, max 300).
  Future<List<MapPin>> postsInBbox({
    required double minLat,
    required double minLng,
    required double maxLat,
    required double maxLng,
    bool friendsOnly = false,
  }) async {
    try {
      final rows = await _client.rpc(
        'get_posts_in_bbox',
        params: {
          'p_min_lat': minLat,
          'p_min_lng': minLng,
          'p_max_lat': maxLat,
          'p_max_lng': maxLng,
          'p_friends_only': friendsOnly,
          'p_max_count': 300,
        },
      );
      return [
        for (final r in rows as List) MapPin.fromMap(r as Map<String, dynamic>),
      ];
    } catch (e) {
      throw mapError(e);
    }
  }

  /// "Xem vị trí": posts within [radiusM] of a point, newest first.
  Future<List<PostDetail>> postsAt(
    double lat,
    double lng, {
    double radiusM = 50,
    DateTime? before,
    int count = 20,
  }) async {
    try {
      final rows = await _client.rpc(
        'get_posts_at',
        params: {
          'p_lat': lat,
          'p_lng': lng,
          'p_radius_m': radiusM,
          'p_before': before?.toUtc().toIso8601String(),
          'p_max_count': count,
        },
      );
      return [
        for (final r in rows as List)
          PostDetail.fromMap(r as Map<String, dynamic>),
      ];
    } catch (e) {
      throw mapError(e);
    }
  }

  /// "Trong MD" search results.
  Future<List<PlaceHit>> searchPlaceLabels(String q) async {
    try {
      final rows = await _client.rpc('search_place_labels', params: {'p_q': q});
      return [
        for (final r in rows as List)
          PlaceHit(
            label: (r as Map)['place_label'] as String,
            lat: (r['lat'] as num).toDouble(),
            lng: (r['lng'] as num).toDouble(),
            postCount: (r['post_count'] as num).toInt(),
          ),
      ];
    } catch (e) {
      throw mapError(e);
    }
  }

  Future<PostDetail?> getPost(String id) async {
    try {
      final rows = await _client.rpc('get_post', params: {'p_post_id': id});
      final list = rows as List;
      return list.isEmpty
          ? null
          : PostDetail.fromMap(list.first as Map<String, dynamic>);
    } catch (e) {
      throw mapError(e);
    }
  }

  /// Deletes the row (server checks ownership) and then both files.
  Future<void> delete(String id) async {
    try {
      final rows = await _client.rpc('delete_post', params: {'p_post_id': id});
      final paths = <String>[
        for (final r in rows as List) ...[
          (r as Map)['image_path'] as String,
          r['thumb_path'] as String,
        ],
      ];
      if (paths.isNotEmpty) {
        await _client.storage.from(bucket).remove(paths);
      }
    } catch (e) {
      throw mapError(e);
    }
  }

  static AppException mapError(Object e) {
    if (e is AppException) return e;
    final msg = e.toString();
    const codes = {
      'daily_post_limit': S.errDailyLimit,
      'photo_too_old': S.photoTooOld,
      'account_banned': S.errBanned,
      'gps_inaccurate': S.errGpsInaccurate,
      'post_not_found': S.postNotFound,
    };
    for (final c in codes.entries) {
      if (msg.contains(c.key)) return AppException(c.value);
    }
    if (msg.contains('SocketException') ||
        msg.contains('ClientException') ||
        msg.contains('Failed host lookup')) {
      return const AppException(S.errNetwork);
    }
    if (e is StorageException) return const AppException(S.errUploadFailed);
    return AuthRepository.mapError(e);
  }
}
