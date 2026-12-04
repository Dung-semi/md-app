import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/ui/press_feedback.dart';
import '../../core/push/push_routes.dart';
import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/friend_repository.dart';
import '../../data/message_repository.dart';
import '../../data/providers.dart';

/// One conversation (SPEC 6.7): text only, newest at the bottom, pull older
/// messages by scrolling up (30 at a time), live via Realtime, marks read.
class ChatRoomScreen extends ConsumerStatefulWidget {
  const ChatRoomScreen({super.key, required this.userId});
  final String userId;

  @override
  ConsumerState<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

class _ChatRoomScreenState extends ConsumerState<ChatRoomScreen> {
  final _text = TextEditingController();
  final _scroll = ScrollController();
  late final AppLifecycleListener _life;

  UserSummary? _user;
  List<ChatMessage> _msgs = [];
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = true;
  String? _error;
  int _tmp = 0;

  MessageRepository get _repo => ref.read(messageRepositoryProvider);

  @override
  void initState() {
    super.initState();
    ActiveChat.userId = widget.userId;
    _scroll.addListener(_onScroll);
    _life = AppLifecycleListener(onResume: _refreshNewest);
    _load();
  }

  @override
  void dispose() {
    if (ActiveChat.userId == widget.userId) ActiveChat.userId = null;
    _life.dispose();
    _scroll.dispose();
    _text.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        ref.read(friendRepositoryProvider).profile(widget.userId),
        _repo.messages(widget.userId),
      ]);
      if (!mounted) return;
      final msgs = results[1] as List<ChatMessage>;
      setState(() {
        _user = results[0] as UserSummary?;
        _msgs = msgs;
        _hasMore = msgs.length == MessageRepository.pageSize;
        _loading = false;
      });
      _markRead();
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  /// After the app comes back: Realtime may have missed something.
  Future<void> _refreshNewest() async {
    try {
      final newest = await _repo.messages(widget.userId);
      if (!mounted) return;
      setState(() => _msgs = mergeMessages(_msgs, newest));
      _markRead();
    } on AppException {
      // keep what we have
    }
  }

  Future<void> _markRead() async {
    try {
      await _repo.markRead(widget.userId);
    } on AppException {
      return;
    }
    if (mounted) ref.invalidate(conversationsProvider);
  }

  void _onScroll() {
    // Reversed list: the top (older messages) is maxScrollExtent.
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 300) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    if (_loadingMore || !_hasMore || _msgs.isEmpty) return;
    setState(() => _loadingMore = true);
    try {
      final older = await _repo.messages(
        widget.userId,
        before: _msgs.where((m) => !m.pending).last.createdAt,
      );
      if (!mounted) return;
      setState(() {
        _msgs = mergeMessages(_msgs, older);
        _hasMore = older.length == MessageRepository.pageSize;
        _loadingMore = false;
      });
    } on AppException {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _send() async {
    final body = _text.text.trim();
    if (body.isEmpty) return;
    tapHaptic();
    final temp = ChatMessage(
      id: 'tmp-${_tmp++}',
      fromMe: true,
      body: body,
      createdAt: DateTime.now().toUtc(),
      pending: true,
    );
    setState(() => _msgs = [temp, ..._msgs]);
    _text.clear();
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final sent = await _repo.send(widget.userId, body);
      if (!mounted) return;
      setState(() {
        _msgs = mergeMessages(_msgs.where((m) => m.id != temp.id).toList(), [
          sent,
        ]);
      });
      ref.invalidate(conversationsProvider);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() => _msgs = _msgs.where((m) => m.id != temp.id).toList());
      if (_text.text.isEmpty) _text.text = body;
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
      if (e.message == S.errNotFriends) {
        final u = await ref
            .read(friendRepositoryProvider)
            .profile(widget.userId);
        if (mounted) setState(() => _user = u);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(incomingMessagesProvider, (_, next) {
      final m = next.value;
      if (m == null || m.senderId != widget.userId) return;
      setState(() => _msgs = mergeMessages(_msgs, [m.message]));
      _markRead();
    });

    final canSend = _user?.relation == Relation.friends;
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: InkWell(
          onTap: () => context.push(Routes.userPath(widget.userId)),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              _user?.shownName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(child: _body()),
          if (!_loading && _error == null)
            canSend ? _inputBar() : _cannotSendBar(),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: TextButton(
          onPressed: _load,
          child: Text('$_error\n${S.retry}', textAlign: TextAlign.center),
        ),
      );
    }
    if (_msgs.isEmpty) {
      return Center(
        child: Text(
          S.noMessagesYet,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView.builder(
      controller: _scroll,
      reverse: true,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      itemCount: _msgs.length + (_loadingMore ? 1 : 0),
      itemBuilder: (_, i) {
        if (i == _msgs.length) {
          return const Padding(
            padding: EdgeInsets.all(12),
            child: Center(
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          );
        }
        final m = _msgs[i];
        final older = i + 1 < _msgs.length ? _msgs[i + 1] : null;
        final showDay =
            older == null || !TimeFormat.sameDay(older.createdAt, m.createdAt);
        final sameSenderAsOlder =
            older != null && older.fromMe == m.fromMe && !showDay;
        return Column(
          children: [
            if (showDay) _DayLabel(TimeFormat.dayLabel(m.createdAt)),
            Padding(
              padding: EdgeInsets.only(top: sameSenderAsOlder ? 2 : 8),
              child: _Bubble(m: m),
            ),
          ],
        );
      },
    );
  }

  Widget _inputBar() {
    final scheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                minLines: 1,
                maxLines: 5,
                maxLength: 1000,
                textCapitalization: TextCapitalization.sentences,
                buildCounter:
                    (
                      _, {
                      required currentLength,
                      required isFocused,
                      maxLength,
                    }) => currentLength > 900
                    ? Text('$currentLength/$maxLength')
                    : null,
                decoration: InputDecoration(
                  hintText: S.messageHint,
                  isDense: true,
                  filled: true,
                  fillColor: scheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(24),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            IconButton(
              icon: Icon(Icons.send_rounded, color: scheme.primary),
              onPressed: _send,
            ),
          ],
        ),
      ),
    );
  }

  Widget _cannotSendBar() => SafeArea(
    top: false,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      color: Theme.of(context).colorScheme.surfaceContainerHigh,
      child: Text(
        S.notFriendsCannotSend,
        textAlign: TextAlign.center,
        style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
      ),
    ),
  );
}

class _DayLabel extends StatelessWidget {
  const _DayLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    ),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.m});
  final ChatMessage m;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = m.fromMe ? scheme.primary : scheme.surfaceContainerHighest;
    final fg = m.fromMe ? scheme.onPrimary : scheme.onSurface;
    return Align(
      alignment: m.fromMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.75,
        ),
        child: Opacity(
          opacity: m.pending ? 0.6 : 1,
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              crossAxisAlignment: m.fromMe
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SelectableText(
                  m.body,
                  style: TextStyle(color: fg, fontSize: 16),
                ),
                const SizedBox(height: 2),
                Text(
                  m.pending ? '…' : TimeFormat.clock(m.createdAt),
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.7),
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
