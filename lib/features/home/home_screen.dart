import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/md_logo.dart';
import '../../data/providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _openCamera(BuildContext context, WidgetRef ref) async {
    final posted = await context.push<bool>(Routes.camera);
    if (posted == true && context.mounted) {
      ref.invalidate(myPostsProvider);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(S.posted)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final myPosts = ref.watch(myPostsProvider);
    final latest = myPosts.value?.firstOrNull;
    final showLatest =
        latest != null &&
        DateTime.now().difference(latest.takenAt) < const Duration(hours: 24);
    final repo = ref.watch(postRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            MdLogo(size: 32),
            SizedBox(width: 10),
            Text(S.appName, style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => ref.refresh(myPostsProvider.future),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SizedBox(
              height: 64,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
                onPressed: () => _openCamera(context, ref),
                icon: const Icon(Icons.photo_camera, size: 28),
                label: const Text(
                  S.takePhoto,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ),
            if (showLatest) ...[
              const SizedBox(height: 20),
              Text(
                '${S.yourPhoto} · ${TimeFormat.relative(latest.takenAt)}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              InkWell(
                onTap: () => context.push(Routes.postPath(latest.id)),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: CachedNetworkImage(
                      imageUrl: repo.publicUrl(latest.fullPath),
                      fit: BoxFit.cover,
                      placeholder: (_, _) => CachedNetworkImage(
                        imageUrl: repo.publicUrl(latest.thumbPath),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.place, size: 18, color: scheme.primary),
                  const SizedBox(width: 4),
                  Expanded(child: Text(latest.placeLabel)),
                  if (latest.isAnonymous)
                    Icon(Icons.lock, size: 16, color: scheme.onSurfaceVariant),
                ],
              ),
            ],
            const SizedBox(height: 32),
            Icon(
              Icons.explore_outlined,
              size: 40,
              color: scheme.onSurfaceVariant,
            ),
            const SizedBox(height: 8),
            Text(
              S.homeComingSoon,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
