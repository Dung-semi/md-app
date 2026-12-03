import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../data/auth_repository.dart';
import '../../data/friend_repository.dart';
import '../../data/providers.dart';
import 'friend_widgets.dart';

/// Bạn bè (SPEC 6.8): search by username, requests with a count, friends.
class FriendsScreen extends ConsumerStatefulWidget {
  const FriendsScreen({super.key});

  @override
  ConsumerState<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends ConsumerState<FriendsScreen> {
  final _q = TextEditingController();
  Timer? _debounce;
  int _seq = 0;
  bool _searching = false;
  List<UserSummary>? _results;
  String? _searchError;

  @override
  void dispose() {
    _debounce?.cancel();
    _q.dispose();
    super.dispose();
  }

  /// Our own server (not Nominatim), so searching while typing is fine.
  void _onChanged(String v) {
    _debounce?.cancel();
    final q = v.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() {
        _results = null;
        _searchError = null;
        _searching = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    final seq = ++_seq;
    setState(() => _searching = true);
    try {
      final r = await ref.read(friendRepositoryProvider).search(q);
      if (!mounted || seq != _seq) return;
      setState(() {
        _results = r;
        _searchError = null;
        _searching = false;
      });
    } on AppException catch (e) {
      if (!mounted || seq != _seq) return;
      setState(() {
        _searchError = e.message;
        _searching = false;
      });
    }
  }

  void _openUser(UserSummary u) => context.push(Routes.userPath(u.id));

  @override
  Widget build(BuildContext context) {
    final friends = ref.watch(friendsProvider);
    final requests = ref.watch(friendRequestsProvider);
    final muted = TextStyle(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );

    final incoming = requests.value?.where((r) => r.incoming).toList() ?? [];
    final outgoing = requests.value?.where((r) => !r.incoming).toList() ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text(S.friends)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(friendsProvider);
          ref.invalidate(friendRequestsProvider);
          await ref.read(friendsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _q,
                onChanged: _onChanged,
                autocorrect: false,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: S.findFriendsHint,
                  prefixIcon: const Icon(Icons.search),
                  prefixText: '@',
                  suffixIcon: _q.text.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _q.clear();
                            _onChanged('');
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(28),
                  ),
                ),
              ),
            ),
            if (_q.text.trim().isNotEmpty) ...[
              if (_searching)
                const LinearProgressIndicator(minHeight: 2)
              else
                const SizedBox(height: 2),
              if (_searchError != null)
                ListTile(title: Text(_searchError!))
              else if (_results != null && _results!.isEmpty)
                ListTile(title: Text(S.noUsersFound, style: muted))
              else
                for (final u in _results ?? <UserSummary>[])
                  _UserTile(
                    user: u,
                    onTap: () => _openUser(u),
                    trailing: RelationButton(
                      key: ValueKey('s${u.id}${u.relation}'),
                      user: u,
                    ),
                  ),
              const Divider(),
            ],
            if (incoming.isNotEmpty) ...[
              _Header('${S.friendRequests} (${incoming.length})'),
              for (final r in incoming)
                _UserTile(
                  user: r.user,
                  onTap: () => _openUser(r.user),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: S.decline,
                        icon: const Icon(Icons.close),
                        onPressed: () => runFriendAction(
                          context,
                          ref,
                          (repo) => repo.respond(r.user.id, accept: false),
                        ),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(96, 40),
                        ),
                        onPressed: () => runFriendAction(
                          context,
                          ref,
                          (repo) => repo.respond(r.user.id, accept: true),
                        ),
                        child: const Text(S.accept),
                      ),
                    ],
                  ),
                ),
            ],
            _Header(
              friends.value == null
                  ? S.friends
                  : '${S.friends} (${friends.value!.length})',
            ),
            friends.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ListTile(
                title: Text(e is AppException ? e.message : S.errUnknown),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(friendsProvider),
                  child: const Text(S.retry),
                ),
              ),
              data: (list) => list.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      child: Text(S.noFriends, style: muted),
                    )
                  : Column(
                      children: [
                        for (final u in list)
                          _UserTile(
                            user: u,
                            onTap: () => _openUser(u),
                            trailing: const Icon(Icons.chevron_right),
                          ),
                      ],
                    ),
            ),
            if (outgoing.isNotEmpty) ...[
              _Header('${S.sentRequests} (${outgoing.length})'),
              for (final r in outgoing)
                _UserTile(
                  user: r.user,
                  onTap: () => _openUser(r.user),
                  trailing: TextButton(
                    onPressed: () => runFriendAction(
                      context,
                      ref,
                      (repo) => repo.remove(r.user.id),
                    ),
                    child: const Text(S.cancelRequest),
                  ),
                ),
            ],
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}

class _UserTile extends StatelessWidget {
  const _UserTile({required this.user, required this.onTap, this.trailing});
  final UserSummary user;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onTap,
    leading: UserAvatar(letter: user.initial),
    title: Text(user.shownName, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text('@${user.username}'),
    trailing: trailing,
  );
}
