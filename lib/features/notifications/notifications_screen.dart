import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/push/push_routes.dart';
import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/notification_repository.dart';
import '../../data/providers.dart';
import '../friends/friend_widgets.dart';

/// 🔔 in the Home app bar, with the unread count.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(unreadNotificationCountProvider);
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: S.notifications,
      onPressed: () => context.push(Routes.notifications),
      icon: Badge(
        isLabelVisible: n > 0,
        label: Text(n > 99 ? '99+' : '$n'),
        backgroundColor: scheme.secondary,
        textColor: scheme.onSecondary,
        child: const Icon(Icons.notifications_outlined),
      ),
    );
  }
}

/// Thông báo trong app (SPEC 6.10): comments on my photos, friend requests,
/// accepted requests. Opening the screen marks everything read; items that
/// were unread stay highlighted until you leave.
class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  List<AppNotification>? _items;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(notificationRepositoryProvider);
    try {
      final items = await repo.list();
      if (!mounted) return;
      setState(() {
        _items = items;
        _error = null;
      });
      if (items.any((n) => n.unread)) {
        await repo.markAllRead();
        if (mounted) ref.invalidate(notificationsProvider);
      }
    } on AppException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    return Scaffold(
      appBar: AppBar(title: const Text(S.notifications)),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _error != null
            ? ListView(
                children: [
                  ListTile(
                    title: Text(_error!),
                    trailing: TextButton(
                      onPressed: _load,
                      child: const Text(S.retry),
                    ),
                  ),
                ],
              )
            : items == null
            ? const Center(child: CircularProgressIndicator())
            : items.isEmpty
            ? ListView(
                children: [
                  const SizedBox(height: 120),
                  Icon(
                    Icons.notifications_none,
                    size: 56,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: 12),
                  const Text(S.noNotifications, textAlign: TextAlign.center),
                ],
              )
            : ListView.builder(
                itemCount: items.length,
                itemBuilder: (_, i) => _NotificationTile(n: items[i]),
              ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.n});
  final AppNotification n;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = switch (n.type) {
      NotificationType.comment => Icons.mode_comment_outlined,
      NotificationType.friendRequest => Icons.person_add_alt,
      NotificationType.friendAccepted => Icons.how_to_reg_outlined,
      NotificationType.unknown => Icons.notifications_none,
    };
    final name = n.actorName;
    return Material(
      color: n.unread
          ? scheme.primaryContainer.withValues(alpha: 0.35)
          : Colors.transparent,
      child: ListTile(
        onTap: () {
          final route = routeForPush({'type': n.pushType, 'ref_id': n.refId});
          if (route != null) context.push(route);
        },
        leading: Stack(
          clipBehavior: Clip.none,
          children: [
            UserAvatar(
              letter: name.isEmpty
                  ? '?'
                  : String.fromCharCode(name.runes.first).toUpperCase(),
              radius: 22,
            ),
            Positioned(
              right: -4,
              bottom: -4,
              child: CircleAvatar(
                radius: 11,
                backgroundColor: scheme.surface,
                child: Icon(icon, size: 14, color: scheme.primary),
              ),
            ),
          ],
        ),
        title: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: n.action),
            ],
          ),
        ),
        subtitle: Text(TimeFormat.relative(n.createdAt)),
      ),
    );
  }
}
