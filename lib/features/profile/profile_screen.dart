import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/strings.dart';
import '../../data/auth_repository.dart';
import '../../data/providers.dart';
import 'my_photos_section.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(S.logoutConfirm),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(S.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(S.logout),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authRepositoryProvider).signOut();
    } on AppException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text(S.tabMe)),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myPostsProvider.future),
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
            const SizedBox(height: 24),
            Text(S.myPhotos, style: Theme.of(context).textTheme.titleMedium),
            const MyPhotosSection(),
            const SizedBox(height: 24),
            Text(S.settings, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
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
