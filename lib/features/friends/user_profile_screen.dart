import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../data/auth_repository.dart';
import '../../data/friend_repository.dart';
import '../../data/providers.dart';
import '../map/map_screen.dart';
import 'friend_widgets.dart';

final _userProfileProvider = FutureProvider.autoDispose
    .family<UserSummary?, String>(
      (ref, id) => ref.watch(friendRepositoryProvider).profile(id),
    );

final _userPostsProvider = FutureProvider.autoDispose
    .family<List<FriendPost>, String>(
      (ref, id) => ref.watch(friendRepositoryProvider).userPosts(id),
    );

/// Trang cá nhân người khác (SPEC 6.9). Friends see a small map of the
/// places this person photographed (non-anonymous only) and a grid.
/// Everyone else sees only the name and the friend button.
class UserProfileScreen extends ConsumerWidget {
  const UserProfileScreen({super.key, required this.userId});
  final String userId;

  void _refresh(WidgetRef ref) {
    ref.invalidate(_userProfileProvider(userId));
    ref.invalidate(_userPostsProvider(userId));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(_userProfileProvider(userId));
    return Scaffold(
      appBar: AppBar(title: Text(profile.value?.shownName ?? '')),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: TextButton(
            onPressed: () => _refresh(ref),
            child: Text(
              '${e is AppException ? e.message : S.errUnknown}\n${S.retry}',
            ),
          ),
        ),
        data: (u) => u == null
            ? const Center(child: Text(S.userNotFound))
            : RefreshIndicator(
                onRefresh: () async => _refresh(ref),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    _Header(user: u, onChanged: () => _refresh(ref)),
                    const SizedBox(height: 24),
                    if (u.relation == Relation.friends)
                      _FriendContent(userId: userId)
                    else if (u.relation != Relation.self)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Column(
                          children: [
                            Icon(
                              Icons.lock_outline,
                              size: 40,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              S.notFriendsYet,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.user, required this.onChanged});
  final UserSummary user;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final isFriend = user.relation == Relation.friends;
    return Column(
      children: [
        Row(
          children: [
            UserAvatar(letter: user.initial, radius: 32),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    user.shownName,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(
                    '@${user.username}',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (isFriend)
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text(S.message),
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text(S.chatComingSoon)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                  ),
                  icon: const Icon(Icons.person_remove_outlined),
                  label: const Text(S.unfriend),
                  onPressed: () async {
                    if (!await confirmUnfriend(context, user.shownName)) {
                      return;
                    }
                    if (!context.mounted) return;
                    final r = await runFriendAction(
                      context,
                      ref,
                      (repo) => repo.remove(user.id),
                    );
                    if (r != null) onChanged();
                  },
                ),
              ),
            ],
          )
        else if (user.relation != Relation.self)
          Row(
            children: [
              RelationButton(
                key: ValueKey(user.relation),
                user: user,
                onChanged: (_) => onChanged(),
              ),
              if (user.relation == Relation.incoming) ...[
                const SizedBox(width: 12),
                TextButton(
                  onPressed: () async {
                    final r = await runFriendAction(
                      context,
                      ref,
                      (repo) => repo.respond(user.id, accept: false),
                    );
                    if (r != null) onChanged();
                  },
                  child: const Text(S.decline),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _FriendContent extends ConsumerWidget {
  const _FriendContent({required this.userId});
  final String userId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final posts = ref.watch(_userPostsProvider(userId));
    final repo = ref.watch(postRepositoryProvider);
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return posts.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text(e is AppException ? e.message : S.errUnknown),
      data: (list) {
        if (list.isEmpty) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(child: Text(S.friendNoPhotos, style: muted)),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${S.placesBeen} (${list.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: SizedBox(height: 240, child: _MiniMap(posts: list)),
            ),
            const SizedBox(height: 16),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: list.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
              ),
              itemBuilder: (_, i) => InkWell(
                onTap: () => context.push(Routes.postPath(list[i].id)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: CachedNetworkImage(
                    imageUrl: repo.publicUrl(list[i].thumbPath),
                    fit: BoxFit.cover,
                    memCacheWidth: 360,
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MiniMap extends ConsumerWidget {
  const _MiniMap({required this.posts});
  final List<FriendPost> posts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(mapStyleProvider);
    final repo = ref.watch(postRepositoryProvider);
    final points = [for (final p in posts) LatLng(p.lat, p.lng)];
    return style.when(
      loading: () => const ColoredBox(color: Colors.black12),
      error: (_, _) => const ColoredBox(color: Colors.black12),
      data: (s) => FlutterMap(
        options: MapOptions(
          initialCameraFit: CameraFit.coordinates(
            coordinates: points,
            padding: const EdgeInsets.all(40),
            maxZoom: 15,
          ),
          minZoom: 3,
          maxZoom: 18,
          // Pinch/double-tap only, so the page still scrolls.
          interactionOptions: const InteractionOptions(
            flags: InteractiveFlag.pinchZoom | InteractiveFlag.doubleTapZoom,
          ),
        ),
        children: [
          VectorTileLayer(
            theme: s.theme,
            sprites: s.sprites,
            tileProviders: s.providers,
            maximumZoom: 19,
          ),
          MarkerLayer(
            markers: [
              for (final p in posts)
                Marker(
                  point: LatLng(p.lat, p.lng),
                  width: 36,
                  height: 36,
                  child: GestureDetector(
                    onTap: () => context.push(Routes.postPath(p.id)),
                    child: PhotoPin(url: repo.publicUrl(p.thumbPath)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
