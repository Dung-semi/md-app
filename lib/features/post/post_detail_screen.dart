import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import '../map/map_focus.dart';
import 'post_widgets.dart';

/// Chi tiết ảnh (SPEC 6.5). Comments and report come in phase 4.
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});
  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  bool _deleting = false;

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.deletePhoto),
        content: const Text(S.deletePhotoConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(S.delete),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _deleting = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(postRepositoryProvider).delete(widget.postId);
      ref.invalidate(myPostsProvider);
      messenger.showSnackBar(const SnackBar(content: Text(S.deleted)));
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final post = ref.watch(postDetailProvider(widget.postId));
    final mine = post.value?.isMine ?? false;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (mine)
            PopupMenuButton<String>(
              enabled: !_deleting,
              onSelected: (v) {
                if (v == 'delete') _delete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete_outline),
                    title: Text(S.deletePhoto),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
        ],
      ),
      body: post.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _Message(
          text: e is AppException ? e.message : S.errUnknown,
          onRetry: () => ref.invalidate(postDetailProvider(widget.postId)),
        ),
        data: (p) => p == null
            ? const _Message(text: S.postNotFound)
            : Stack(
                children: [
                  _PostBody(post: p),
                  if (_deleting)
                    const ColoredBox(
                      color: Colors.black26,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
      ),
    );
  }
}

class _PostBody extends ConsumerWidget {
  const _PostBody({required this.post});
  final PostDetail post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(postRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    final author = authorLabel(post);

    return ListView(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: PostImage(
            fullUrl: repo.publicUrl(post.imagePath),
            thumbUrl: repo.publicUrl(post.thumbPath),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.place, size: 20, color: scheme.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(post.placeLabel, style: text.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                TimeFormat.relativeAndFull(post.takenAt),
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
              if (post.caption.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(post.caption, style: text.bodyLarge),
              ],
              const SizedBox(height: 12),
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
                      author,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                icon: const Icon(Icons.map_outlined),
                label: const Text(S.viewOnMap),
                onPressed: () {
                  ref
                      .read(mapFocusProvider.notifier)
                      .focus(MapFocus(post.lat, post.lng));
                  context.go(Routes.map);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.onRetry});
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center),
            if (onRetry != null)
              TextButton(onPressed: onRetry, child: const Text(S.retry)),
          ],
        ),
      ),
    );
  }
}
