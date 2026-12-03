import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';

/// Like state shared by every screen (feed, detail), keyed by post id.
class LikesNotifier extends Notifier<Map<String, LikeState>> {
  final _pending = <String, bool>{};

  @override
  Map<String, LikeState> build() {
    ref.watch(authStateProvider);
    return const {};
  }

  Future<void> load(List<String> ids) async {
    if (ids.isEmpty) return;
    try {
      final fresh = await ref.read(postRepositoryProvider).likeStates(ids);
      state = {...state, ...fresh};
    } on AppException {
      // Hearts just stay hidden until the next load.
    }
  }

  /// Optimistic: updates at once, then syncs with the server; rolls back
  /// on error. Returns the error message, if any.
  Future<String?> setLiked(String id, bool liked) async {
    final before = state[id] ?? const LikeState(count: 0, likedByMe: false);
    if (before.likedByMe == liked && !_pending.containsKey(id)) return null;
    state = {...state, id: before.toggled(liked)};
    _pending[id] = liked;
    try {
      final s = await ref.read(postRepositoryProvider).setLike(id, liked);
      if (_pending[id] == liked) {
        _pending.remove(id);
        state = {...state, id: s};
      }
      return null;
    } on AppException catch (e) {
      if (_pending[id] == liked) {
        _pending.remove(id);
        state = {...state, id: before};
      }
      return e.message;
    }
  }
}

final likesProvider = NotifierProvider<LikesNotifier, Map<String, LikeState>>(
  LikesNotifier.new,
);

/// ♡ 12 — tap to like / unlike.
class LikeButton extends ConsumerWidget {
  const LikeButton({super.key, required this.postId, this.size = 26});
  final String postId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(likesProvider.select((m) => m[postId]));
    final scheme = Theme.of(context).colorScheme;
    final liked = s?.likedByMe ?? false;
    return InkWell(
      borderRadius: BorderRadius.circular(24),
      onTap: s == null
          ? null
          : () async {
              final err = await ref
                  .read(likesProvider.notifier)
                  .setLiked(postId, !liked);
              if (err != null && context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(err)));
              }
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
              child: Icon(
                liked ? Icons.favorite : Icons.favorite_border,
                key: ValueKey(liked),
                size: size,
                color: liked ? const Color(0xFFFF3B5C) : scheme.onSurface,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              s == null ? '' : '${s.count}',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: size * 0.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Double-tap the photo to like it (never unlikes), with a big heart pop
/// like Instagram. Single taps still go to [onTap].
class DoubleTapLike extends ConsumerStatefulWidget {
  const DoubleTapLike({
    super.key,
    required this.postId,
    required this.child,
    this.onTap,
  });
  final String postId;
  final Widget child;
  final VoidCallback? onTap;

  @override
  ConsumerState<DoubleTapLike> createState() => _DoubleTapLikeState();
}

class _DoubleTapLikeState extends ConsumerState<DoubleTapLike>
    with SingleTickerProviderStateMixin {
  late final _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Future<void> _like() async {
    unawaited(_anim.forward(from: 0));
    final err = await ref
        .read(likesProvider.notifier)
        .setLiked(widget.postId, true);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onDoubleTap: _like,
      child: Stack(
        fit: StackFit.passthrough,
        alignment: Alignment.center,
        children: [
          widget.child,
          AnimatedBuilder(
            animation: _anim,
            builder: (_, _) {
              final t = _anim.value;
              if (t == 0 || t == 1) return const SizedBox.shrink();
              // Pop in, hold, fade out.
              final scale = t < 0.25
                  ? Curves.easeOutBack.transform(t / 0.25)
                  : 1.0;
              final opacity = t < 0.7 ? 1.0 : 1 - (t - 0.7) / 0.3;
              return IgnorePointer(
                child: Opacity(
                  opacity: opacity.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: scale,
                    child: const Icon(
                      Icons.favorite,
                      size: 110,
                      color: Colors.white,
                      shadows: [Shadow(blurRadius: 24, color: Colors.black45)],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
