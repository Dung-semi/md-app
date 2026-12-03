import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';

/// "Ảnh của tôi": thumbnails grouped by month, newest first, 🔒 on
/// anonymous posts (SPEC 6.8).
class MyPhotosSection extends ConsumerStatefulWidget {
  const MyPhotosSection({super.key});

  @override
  ConsumerState<MyPhotosSection> createState() => _MyPhotosSectionState();
}

class _MyPhotosSectionState extends ConsumerState<MyPhotosSection> {
  static const _page = 60;
  final List<MyPost> _more = [];
  bool _loadingMore = false;
  bool _noMore = false;

  Future<void> _loadMore(List<MyPost> all) async {
    if (_loadingMore || all.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final next = await ref
          .read(postRepositoryProvider)
          .myPosts(before: all.last.takenAt, count: _page);
      if (!mounted) return;
      setState(() {
        _more.addAll(next);
        _noMore = next.length < _page;
      });
    } on AppException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // A fresh first page (after post/delete) resets the extra pages.
    ref.listen(myPostsProvider, (_, _) {
      _more.clear();
      _noMore = false;
    });
    final posts = ref.watch(myPostsProvider);
    final repo = ref.watch(postRepositoryProvider);
    final text = Theme.of(context).textTheme;

    return posts.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => ListTile(
        leading: const Icon(Icons.error_outline),
        title: Text(e is AppException ? e.message : S.errUnknown),
        trailing: IconButton(
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(myPostsProvider),
        ),
      ),
      data: (base) {
        final all = [...base, ..._more];
        if (all.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(S.noPhotosYet, textAlign: TextAlign.center),
          );
        }
        // Group consecutive posts by Vietnam month (list is newest first).
        final groups = <int, List<MyPost>>{};
        for (final p in all) {
          groups.putIfAbsent(TimeFormat.monthKey(p.takenAt), () => []).add(p);
        }
        final canLoadMore = !_noMore && base.length >= _page;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final g in groups.values) ...[
              Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 8),
                child: Text(
                  TimeFormat.monthLabel(g.first.takenAt),
                  style: text.titleSmall,
                ),
              ),
              GridView.count(
                crossAxisCount: 3,
                mainAxisSpacing: 3,
                crossAxisSpacing: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final p in g)
                    _Tile(post: p, url: repo.publicUrl(p.thumbPath)),
                ],
              ),
            ],
            if (canLoadMore)
              Center(
                child: TextButton(
                  onPressed: _loadingMore ? null : () => _loadMore(all),
                  child: _loadingMore
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text(S.loadMore),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.post, required this.url});
  final MyPost post;
  final String url;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: () => context.push(Routes.postPath(post.id)),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              placeholder: (_, _) =>
                  ColoredBox(color: scheme.surfaceContainerHighest),
              errorWidget: (_, _, _) => ColoredBox(
                color: scheme.surfaceContainerHighest,
                child: const Icon(Icons.broken_image_outlined),
              ),
            ),
          ),
          if (post.isAnonymous || post.isHidden)
            Positioned(
              right: 4,
              top: 4,
              child: Row(
                children: [
                  if (post.isHidden)
                    const _Badge(icon: Icons.visibility_off_outlined),
                  if (post.isAnonymous) const _Badge(icon: Icons.lock),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(left: 2),
      padding: const EdgeInsets.all(3),
      decoration: const BoxDecoration(
        color: Colors.black54,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 14, color: Colors.white),
    );
  }
}
