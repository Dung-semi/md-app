import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/press_feedback.dart';
import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import '../map/map_focus.dart';
import 'likes.dart';
import 'photo_saver.dart';
import 'post_widgets.dart';

const _commentMax = 500;
const _commentPage = 50;

/// Chi tiết ảnh (SPEC 6.5): photo, info, comments (old -> new), comment
/// box, menu with Báo cáo (others) / Xóa ảnh (mine).
class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});
  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  bool _busy = false;

  final List<Comment> _comments = [];
  bool _commentsLoading = true;
  bool _commentsMore = false;
  String? _commentsError;

  final _input = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _loadComments();
    Future.microtask(
      () => ref.read(likesProvider.notifier).load([widget.postId]),
    );
    _input.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  PostRepository get _repo => ref.read(postRepositoryProvider);

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ---------------------------------------------------------------------------
  // comments
  // ---------------------------------------------------------------------------

  Future<void> _loadComments({bool more = false}) async {
    setState(() {
      _commentsLoading = true;
      _commentsError = null;
    });
    try {
      final rows = await _repo.comments(
        widget.postId,
        after: more && _comments.isNotEmpty ? _comments.last.createdAt : null,
        count: _commentPage,
      );
      if (!mounted) return;
      setState(() {
        if (!more) _comments.clear();
        _comments.addAll(rows);
        _commentsMore = rows.length == _commentPage;
        _commentsLoading = false;
      });
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _commentsLoading = false;
        _commentsError = e.message;
      });
    }
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || body.length > _commentMax || _sending) return;
    tapHaptic();
    setState(() => _sending = true);
    try {
      await _repo.addComment(widget.postId, body);
      _input.clear();
      if (!mounted) return;
      FocusScope.of(context).unfocus();
      await _loadComments();
    } on AppException catch (e) {
      if (mounted) _toast(e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(Comment c) async {
    final ok = await _confirm(
      title: S.deleteComment,
      body: S.deleteCommentConfirm,
      action: S.delete,
      destructive: true,
    );
    if (ok != true) return;
    try {
      await _repo.deleteComment(c.id);
      if (!mounted) return;
      setState(() => _comments.removeWhere((x) => x.id == c.id));
      _toast(S.commentDeleted);
    } on AppException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _commentMenu(Comment c) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy),
              title: const Text(S.copy),
              onTap: () => Navigator.pop(ctx, 'copy'),
            ),
            if (c.canDelete)
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: const Text(S.deleteComment),
                onTap: () => Navigator.pop(ctx, 'delete'),
              ),
            if (!c.isMine)
              ListTile(
                leading: const Icon(Icons.flag_outlined),
                title: const Text(S.report),
                onTap: () => Navigator.pop(ctx, 'report'),
              ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case 'copy':
        await Clipboard.setData(ClipboardData(text: c.body));
      case 'delete':
        await _deleteComment(c);
      case 'report':
        await _report('comment', c.id);
    }
  }

  // ---------------------------------------------------------------------------
  // report / delete post
  // ---------------------------------------------------------------------------

  Future<void> _report(String type, String id) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(type == 'post' ? S.reportPostTitle : S.reportCommentTitle),
        children: [
          for (final r in S.reportReasons)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, r),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              child: Text(r),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            child: Text(
              S.cancel,
              style: TextStyle(color: Theme.of(ctx).colorScheme.primary),
            ),
          ),
        ],
      ),
    );
    if (reason == null || !mounted) return;
    try {
      final isNew = await _repo.report(type, id, reason);
      if (!mounted) return;
      _toast(isNew ? S.reported : S.alreadyReported);
      if (type == 'post') {
        ref.invalidate(postDetailProvider(widget.postId));
      } else {
        await _loadComments();
      }
    } on AppException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _deletePost() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final ok = await _confirm(
      title: S.deletePhoto,
      body: S.deletePhotoConfirm,
      action: S.delete,
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await _repo.delete(widget.postId);
      ref.invalidate(myPostsProvider);
      messenger.showSnackBar(const SnackBar(content: Text(S.deleted)));
      if (mounted) Navigator.of(context).pop(true);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String body,
    required String action,
    bool destructive = false,
  }) => showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(S.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(88, 44),
            foregroundColor: destructive
                ? Theme.of(ctx).colorScheme.onError
                : null,
            backgroundColor: destructive
                ? Theme.of(ctx).colorScheme.error
                : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );

  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final post = ref.watch(postDetailProvider(widget.postId));
    final p = post.value;

    return Scaffold(
      appBar: AppBar(
        actions: [
          if (p != null)
            PopupMenuButton<String>(
              enabled: !_busy,
              onSelected: (v) {
                if (v == 'delete') _deletePost();
                if (v == 'report') _report('post', p.id);
              },
              itemBuilder: (_) => [
                if (p.isMine)
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      leading: Icon(Icons.delete_outline),
                      title: Text(S.deletePhoto),
                      contentPadding: EdgeInsets.zero,
                    ),
                  )
                else
                  const PopupMenuItem(
                    value: 'report',
                    child: ListTile(
                      leading: Icon(Icons.flag_outlined),
                      title: Text(S.report),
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
                  Column(
                    children: [
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: () async {
                            ref.invalidate(postDetailProvider(widget.postId));
                            await _loadComments();
                          },
                          child: ListView(
                            children: [
                              _PostInfo(post: p),
                              const Divider(height: 1),
                              ..._commentSection(),
                              const SizedBox(height: 16),
                            ],
                          ),
                        ),
                      ),
                      _CommentBox(
                        controller: _input,
                        sending: _sending,
                        onSend: _send,
                      ),
                    ],
                  ),
                  if (_busy)
                    const ColoredBox(
                      color: Colors.black26,
                      child: Center(child: CircularProgressIndicator()),
                    ),
                ],
              ),
      ),
    );
  }

  List<Widget> _commentSection() {
    final scheme = Theme.of(context).colorScheme;
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          _comments.isEmpty
              ? S.comments
              : '${S.comments} (${_comments.length}${_commentsMore ? '+' : ''})',
          style: Theme.of(context).textTheme.titleMedium,
        ),
      ),
      for (final c in _comments)
        _CommentTile(comment: c, onLongPress: () => _commentMenu(c)),
      if (_commentsLoading)
        const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        )
      else if (_commentsError != null)
        Center(
          child: Column(
            children: [
              Text(_commentsError!),
              TextButton(onPressed: _loadComments, child: const Text(S.retry)),
            ],
          ),
        )
      else if (_comments.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            S.noComments,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
        )
      else if (_commentsMore)
        Center(
          child: TextButton(
            onPressed: () => _loadComments(more: true),
            child: const Text(S.loadMore),
          ),
        ),
    ];
  }
}

class _PostInfo extends ConsumerWidget {
  const _PostInfo({required this.post});
  final PostDetail post;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(postRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DoubleTapLike(
          postId: post.id,
          child: AspectRatio(
            aspectRatio: 1,
            child: PostImage(
              fullUrl: repo.publicUrl(post.imagePath),
              thumbUrl: repo.publicUrl(post.thumbPath),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Row(
            children: [
              LikeButton(postId: post.id),
              const Spacer(),
              _SaveButton(post: post),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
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
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: (post.isMine || post.authorId == null)
                    ? null
                    : () => context.push(Routes.userPath(post.authorId!)),
                child: Row(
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

class _SaveButton extends ConsumerStatefulWidget {
  const _SaveButton({required this.post});
  final PostDetail post;

  @override
  ConsumerState<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends ConsumerState<_SaveButton> {
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await PhotoSaver.save(
        ref.read(postRepositoryProvider).publicUrl(widget.post.imagePath),
        widget.post.id,
      );
      messenger.showSnackBar(const SnackBar(content: Text(S.saved)));
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: S.savePhoto,
    onPressed: _saving ? null : _save,
    icon: _saving
        ? const SizedBox.square(
            dimension: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : const Icon(Icons.download_rounded, size: 28),
  );
}

/// A comment always shows the commenter's name and nothing that says
/// whether they own the post (SPEC 7.4).
class _CommentTile extends StatelessWidget {
  const _CommentTile({required this.comment, required this.onLongPress});
  final Comment comment;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final name = comment.authorShownName;
    return InkWell(
      onLongPress: onLongPress,
      onTap: comment.isMine
          ? null
          : () => context.push(Routes.userPath(comment.authorId)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 4, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: scheme.primaryContainer,
              child: Text(
                name.isEmpty ? '?' : name.characters.first.toUpperCase(),
                style: TextStyle(color: scheme.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: name,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: '  ${TimeFormat.relative(comment.createdAt)}',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(comment.body),
                ],
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.more_vert,
                size: 18,
                color: scheme.onSurfaceVariant,
              ),
              onPressed: onLongPress,
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentBox extends StatelessWidget {
  const _CommentBox({
    required this.controller,
    required this.sending,
    required this.onSend,
  });
  final TextEditingController controller;
  final bool sending;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final len = controller.text.trim().length;
    final canSend = len > 0 && len <= _commentMax && !sending;
    return Material(
      color: scheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: _commentMax,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    hintText: S.commentHint,
                    isDense: true,
                    counterText: len > _commentMax - 100
                        ? '$len/$_commentMax'
                        : '',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: S.send,
                onPressed: canSend ? onSend : null,
                icon: sending
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Icon(Icons.send, color: canSend ? scheme.primary : null),
              ),
            ],
          ),
        ),
      ),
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
