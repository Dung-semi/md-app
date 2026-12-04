import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/press_feedback.dart';
import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';

/// Like state shared by every screen (feed, detail), keyed by post id.
class LikesNotifier extends Notifier<Map<String, LikeState>> {
  /// Bumped on every tap, so a slower, older server answer (a load that
  /// started before the tap) never overwrites what the user just did.
  final _version = <String, int>{};

  /// Taps on one post are sent to the server one after another, in order.
  final _queue = <String, Future<void>>{};

  @override
  Map<String, LikeState> build() {
    ref.watch(authStateProvider);
    return const {};
  }

  Future<void> load(List<String> ids) async {
    if (ids.isEmpty) return;
    final started = {for (final id in ids) id: _version[id] ?? 0};
    try {
      final fresh = await ref.read(postRepositoryProvider).likeStates(ids);
      state = {
        ...state,
        for (final e in fresh.entries)
          if ((_version[e.key] ?? 0) == started[e.key]) e.key: e.value,
      };
    } on AppException {
      // Hearts just stay as they are until the next load.
    }
  }

  /// Optimistic: updates at once, then syncs with the server; rolls back
  /// on error. Returns the error message, if any.
  Future<String?> setLiked(String id, bool liked) async {
    final before = state[id] ?? const LikeState(count: 0, likedByMe: false);
    if (before.likedByMe == liked) return null;
    final v = (_version[id] ?? 0) + 1;
    _version[id] = v;
    state = {...state, id: before.toggled(liked)};

    String? error;
    final job = (_queue[id] ?? Future.value()).then((_) async {
      try {
        final s = await ref.read(postRepositoryProvider).setLike(id, liked);
        if (_version[id] == v) state = {...state, id: s};
      } on AppException catch (e) {
        error = e.message;
        if (_version[id] == v) state = {...state, id: before};
      }
    });
    _queue[id] = job;
    await job;
    return error;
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
              if (!liked) tapHaptic();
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
              duration: const Duration(milliseconds: 450),
              reverseDuration: const Duration(milliseconds: 120),
              transitionBuilder: (c, a) => ScaleTransition(
                scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
                child: c,
              ),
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
    tapHaptic();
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
