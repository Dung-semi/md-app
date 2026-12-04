import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../data/auth_repository.dart';
import '../../data/friend_repository.dart';
import '../../data/providers.dart';

/// Letter avatar (SPEC: no uploaded avatars).
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.letter, this.radius = 20});
  final String letter;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primary,
      foregroundColor: scheme.onPrimary,
      child: Text(
        letter,
        style: TextStyle(fontSize: radius * 0.9, fontWeight: FontWeight.w700),
      ),
    );
  }
}

/// Runs a friend action, refreshes the lists, shows errors.
/// Returns the new relation, or null on error.
Future<Relation?> runFriendAction(
  BuildContext context,
  WidgetRef ref,
  Future<Relation> Function(FriendRepository repo) action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final r = await action(ref.read(friendRepositoryProvider));
    ref.invalidate(friendsProvider);
    ref.invalidate(friendRequestsProvider);
    ref.invalidate(conversationsProvider);
    return r;
  } on AppException catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

Future<bool> confirmUnfriend(BuildContext context, String name) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(S.unfriendConfirm(name)),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text(S.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(88, 44),
            backgroundColor: Theme.of(ctx).colorScheme.error,
            foregroundColor: Theme.of(ctx).colorScheme.onError,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text(S.unfriend),
        ),
      ],
    ),
  );
  return ok == true;
}

/// "Kết bạn" / "Đã gửi" / "Chấp nhận" / "Bạn bè" (SPEC 6.8).
class RelationButton extends ConsumerStatefulWidget {
  const RelationButton({super.key, required this.user, this.onChanged});
  final UserSummary user;
  final ValueChanged<Relation>? onChanged;

  @override
  ConsumerState<RelationButton> createState() => _RelationButtonState();
}

class _RelationButtonState extends ConsumerState<RelationButton> {
  bool _busy = false;
  late Relation _rel = widget.user.relation;

  @override
  void didUpdateWidget(RelationButton old) {
    super.didUpdateWidget(old);
    if (old.user.relation != widget.user.relation) {
      _rel = widget.user.relation;
    }
  }

  Future<void> _do(Future<Relation> Function(FriendRepository) f) async {
    setState(() => _busy = true);
    final r = await runFriendAction(context, ref, f);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (r != null) _rel = r;
    });
    if (r != null) widget.onChanged?.call(r);
  }

  @override
  Widget build(BuildContext context) {
    const size = Size(108, 40);
    if (_busy) {
      return const SizedBox(
        width: 108,
        height: 40,
        child: Center(
          child: SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    final id = widget.user.id;
    switch (_rel) {
      case Relation.self:
        return const SizedBox.shrink();
      case Relation.none:
        return FilledButton(
          style: FilledButton.styleFrom(minimumSize: size),
          onPressed: () => _do((r) => r.send(id)),
          child: const Text(S.addFriend),
        );
      case Relation.outgoing:
        return OutlinedButton(
          style: OutlinedButton.styleFrom(minimumSize: size),
          onPressed: () => _do((r) => r.remove(id)),
          child: const Text(S.requestSent),
        );
      case Relation.incoming:
        return FilledButton(
          style: FilledButton.styleFrom(minimumSize: size),
          onPressed: () => _do((r) => r.respond(id, accept: true)),
          child: const Text(S.accept),
        );
      case Relation.friends:
        return OutlinedButton.icon(
          style: OutlinedButton.styleFrom(minimumSize: size),
          icon: const Icon(Icons.check, size: 18),
          label: const Text(S.friends),
          onPressed: null,
        );
    }
  }
}
