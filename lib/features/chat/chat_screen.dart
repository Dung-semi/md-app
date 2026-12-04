import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../data/auth_repository.dart';
import '../../data/message_repository.dart';
import '../../data/providers.dart';
import '../friends/friend_widgets.dart';

/// Tab "Tin nhắn" (SPEC 6.7): friends + old conversations, newest first.
class ChatScreen extends ConsumerWidget {
  const ChatScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final convs = ref.watch(conversationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(S.tabChat)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(conversationsProvider);
          await ref.read(conversationsProvider.future);
        },
        child: convs.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(
            children: [
              ListTile(
                title: Text(e is AppException ? e.message : S.errUnknown),
                trailing: TextButton(
                  onPressed: () => ref.invalidate(conversationsProvider),
                  child: const Text(S.retry),
                ),
              ),
            ],
          ),
          data: (list) => list.isEmpty
              ? ListView(
                  padding: const EdgeInsets.all(32),
                  children: [
                    const SizedBox(height: 80),
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 56,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 16),
                    const Text(S.noConversations, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    Center(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(160, 44),
                        ),
                        icon: const Icon(Icons.person_add_alt),
                        label: const Text(S.findFriends),
                        onPressed: () => context.push(Routes.friends),
                      ),
                    ),
                  ],
                )
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (_, i) => _ConversationTile(c: list[i]),
                ),
        ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({required this.c});
  final Conversation c;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final unread = c.unreadCount > 0;
    final muted = TextStyle(color: scheme.onSurfaceVariant);
    final subtitle = c.lastBody == null
        ? Text(S.startChat, style: muted.copyWith(fontStyle: FontStyle.italic))
        : Text(
            c.lastFromMe ? '${S.you}: ${c.lastBody}' : c.lastBody!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: unread
                ? TextStyle(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w600,
                  )
                : muted,
          );
    return ListTile(
      onTap: () => context.push(Routes.chatPath(c.userId)),
      leading: UserAvatar(letter: c.initial, radius: 24),
      title: Text(
        c.shownName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: unread ? FontWeight.w700 : null),
      ),
      subtitle: subtitle,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (c.lastAt != null)
            Text(
              TimeFormat.chatListTime(c.lastAt!),
              style: TextStyle(
                fontSize: 12,
                color: unread ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          if (unread) ...[
            const SizedBox(height: 4),
            Badge(
              label: Text(c.unreadCount > 99 ? '99+' : '${c.unreadCount}'),
              backgroundColor: scheme.secondary,
              textColor: scheme.onSecondary,
            ),
          ],
        ],
      ),
    );
  }
}
