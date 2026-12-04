import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/push/push_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/widget/home_widget_service.dart';
import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import 'my_photos_section.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  /// Signs out; a guest is warned first and can go straight to sign-up.
  Future<void> _logout(
    BuildContext context,
    WidgetRef ref, {
    bool toSignup = false,
  }) async {
    final guest = ref.read(authRepositoryProvider).isGuest;
    final router = GoRouter.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(guest ? S.guestLogoutConfirm : S.logoutConfirm),
        content: guest ? const Text(S.guestLogoutWarning) : null,
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(guest ? S.guestLeave : S.logout),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(pushServiceProvider).unregister();
    try {
      await ref.read(authRepositoryProvider).signOut();
      await HomeWidgetService.showSignedOut();
      if (toSignup) router.go(Routes.signup);
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _editName(BuildContext context, WidgetRef ref) async {
    final current = ref.read(myProfileProvider).value?.displayName ?? '';
    final ctrl = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.editDisplayName),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 40,
          decoration: const InputDecoration(hintText: S.displayName),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text(S.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(ctx, ctrl.text),
            child: const Text(S.save),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(friendRepositoryProvider).updateDisplayName(name);
      ref.invalidate(myProfileProvider);
      messenger.showSnackBar(const SnackBar(content: Text(S.savedName)));
    } on AppException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    final scheme = Theme.of(context).colorScheme;
    final friendCount = ref.watch(friendsProvider).value?.length;
    final incoming = ref.watch(incomingRequestCountProvider);

    return Scaffold(
      appBar: AppBar(title: const Text(S.tabMe)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(friendsProvider);
          ref.invalidate(friendRequestsProvider);
          ref.invalidate(myPostsProvider);
          await ref.read(myPostsProvider.future);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            profile.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (e, _) => ListTile(
                leading: const Icon(Icons.error_outline),
                title: Text(e is AppException ? e.message : S.errUnknown),
                trailing: IconButton(
                  icon: const Icon(Icons.refresh),
                  onPressed: () => ref.invalidate(myProfileProvider),
                ),
              ),
              data: (p) => p == null
                  ? const SizedBox.shrink()
                  : Row(
                      children: [
                        CircleAvatar(
                          radius: 32,
                          backgroundColor: scheme.primary,
                          foregroundColor: scheme.onPrimary,
                          child: Text(
                            p.initial,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.shownName,
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                              Text(
                                '@${p.username}',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            if (ref.read(authRepositoryProvider).isGuest) ...[
              const SizedBox(height: 16),
              Card(
                color: scheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        S.guestBanner,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(color: scheme.onSecondaryContainer),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        S.guestBannerHint,
                        style: TextStyle(color: scheme.onSecondaryContainer),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => _logout(context, ref, toSignup: true),
                        child: const Text(S.guestCreateAccount),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.people_outline),
                title: Text(
                  friendCount == null
                      ? S.friends
                      : '${S.friends} ($friendCount)',
                ),
                subtitle: incoming > 0
                    ? Text('${S.friendRequests}: $incoming')
                    : null,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (incoming > 0)
                      Badge(
                        label: Text('$incoming'),
                        backgroundColor: scheme.secondary,
                        textColor: scheme.onSecondary,
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
                onTap: () => context.push(Routes.friends),
              ),
            ),
            const SizedBox(height: 24),
            Text(S.myPhotos, style: Theme.of(context).textTheme.titleMedium),
            const MyPhotosSection(),
            const SizedBox(height: 24),
            Text(S.settings, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.edit_outlined),
                    title: const Text(S.editDisplayName),
                    onTap: () => _editName(context, ref),
                  ),
                  const ListTile(
                    leading: Icon(Icons.info_outline),
                    title: Text(S.version),
                    trailing: Text(S.appVersion),
                  ),
                  const ListTile(
                    leading: Icon(Icons.map_outlined),
                    title: Text(S.mapAttributionTitle),
                    subtitle: Text(S.mapAttribution),
                  ),
                  ListTile(
                    leading: Icon(Icons.logout, color: scheme.error),
                    title: Text(
                      S.logout,
                      style: TextStyle(color: scheme.error),
                    ),
                    onTap: () => _logout(context, ref),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
