import 'package:supabase_flutter/supabase_flutter.dart';

import 'auth_repository.dart';

class Profile {
  const Profile({
    required this.id,
    required this.username,
    this.displayName,
  });

  final String id;
  final String username;
  final String? displayName;

  /// Name to show: display name if set, otherwise the username.
  String get shownName =>
      (displayName != null && displayName!.trim().isNotEmpty)
          ? displayName!.trim()
          : username;

  /// First letter used as the avatar (SPEC: no uploaded avatars).
  String get initial =>
      String.fromCharCode(shownName.runes.first).toUpperCase();

  factory Profile.fromMap(Map<String, dynamic> map) => Profile(
        id: map['id'] as String,
        username: map['username'] as String,
        displayName: map['display_name'] as String?,
      );
}

class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<Profile?> getMyProfile() async {
    final uid = _client.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final row = await _client
          .from('profiles')
          .select('id, username, display_name')
          .eq('id', uid)
          .maybeSingle();
      return row == null ? null : Profile.fromMap(row);
    } catch (e) {
      throw AuthRepository.mapError(e);
    }
  }
}
