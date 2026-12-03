import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import '../post/post_widgets.dart';

/// "Xem vị trí" (SPEC 6.6): every photo within 50 m of a pin, newest first,
/// swiped horizontally.
class PlaceScreen extends ConsumerStatefulWidget {
  const PlaceScreen({super.key, required this.lat, required this.lng});
  final double lat;
  final double lng;

  @override
  ConsumerState<PlaceScreen> createState() => _PlaceScreenState();
}

class _PlaceScreenState extends ConsumerState<PlaceScreen> {
  static const _page = 20;
  final List<PostDetail> _posts = [];
  bool _loading = true;
  bool _noMore = false;
  String? _error;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_noMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final next = await ref
          .read(postRepositoryProvider)
          .postsAt(
            widget.lat,
            widget.lng,
            before: _posts.isEmpty ? null : _posts.last.takenAt,
            count: _page,
          );
      if (!mounted) return;
      setState(() {
        _posts.addAll(next);
        _noMore = next.length < _page;
        _loading = false;
      });
    } on AppException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    }
  }

  Future<void> _open(PostDetail p) async {
    final deleted = await context.push<bool>(Routes.postPath(p.id));
    if (deleted == true && mounted) {
      setState(() => _posts.removeWhere((x) => x.id == p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _posts.isEmpty ? '' : _posts.first.placeLabel;
    return Scaffold(
      appBar: AppBar(
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (_posts.length > 1)
            Center(
              child: Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Text(
                  '${_index + 1}/${_posts.length}${_noMore ? '' : '+'}',
                ),
              ),
            ),
        ],
      ),
      body: _posts.isEmpty
          ? Center(
              child: _loading
                  ? const CircularProgressIndicator()
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error ?? S.noPhotosHere),
                        if (_error != null)
                          TextButton(
                            onPressed: _load,
                            child: const Text(S.retry),
                          ),
                      ],
                    ),
            )
          : PageView.builder(
              itemCount: _posts.length,
              onPageChanged: (i) {
                setState(() => _index = i);
                if (i >= _posts.length - 3 && !_loading && !_noMore) _load();
              },
              itemBuilder: (_, i) => _PlacePostCard(
                post: _posts[i],
                onTap: () => _open(_posts[i]),
              ),
            ),
    );
  }
}

class _PlacePostCard extends ConsumerWidget {
  const _PlacePostCard({required this.post, required this.onTap});
  final PostDetail post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(postRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: AspectRatio(
                aspectRatio: 1,
                child: PostImage(
                  fullUrl: repo.publicUrl(post.imagePath),
                  thumbUrl: repo.publicUrl(post.thumbPath),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.place, size: 20, color: scheme.primary),
                const SizedBox(width: 6),
                Expanded(child: Text(post.placeLabel, style: text.titleMedium)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              TimeFormat.relativeAndFull(post.takenAt),
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (post.caption.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                post.caption,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: text.bodyLarge,
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  post.isAnonymous ? Icons.lock_outline : Icons.person,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    authorLabel(post),
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
