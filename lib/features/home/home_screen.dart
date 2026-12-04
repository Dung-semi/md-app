import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/press_feedback.dart';
import '../notifications/notifications_screen.dart';
import '../../core/utils/nearby.dart';
import '../../core/utils/time_format.dart';
import '../../core/widgets/md_logo.dart';
import '../../data/auth_repository.dart';
import '../../data/local_store.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import '../post/likes.dart';
import '../post/post_widgets.dart';

enum _LocState { locating, noPermission, serviceOff, failed, ready }

/// Trang chính (SPEC 6.2): first page = my photo of the last 24 h (or an
/// empty frame) with the shutter under it; swipe up for "Gần bạn", one
/// photo per page.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _pages = PageController();
  int _page = 0;

  _LocState _loc = _LocState.locating;
  double? _lat;
  double? _lng;
  double? _radius;
  final List<PostDetail> _posts = [];
  bool _loading = false;
  bool _noMore = false;
  String? _error;
  int _loadSeq = 0;

  @override
  void initState() {
    super.initState();
    _initNearby();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _openCamera() async {
    final posted = await context.push<bool>(Routes.camera);
    if (posted == true && mounted) {
      ref.invalidate(myPostsProvider);
      if (_page != 0) _pages.jumpToPage(0);
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text(S.posted)));
    }
  }

  // ---------------------------------------------------------------------------
  // "Gần bạn"
  // ---------------------------------------------------------------------------

  /// Never asks for permission by itself; the user taps "Cho phép vị trí".
  Future<void> _initNearby() async {
    final seq = ++_loadSeq;
    setState(() {
      _loc = _LocState.locating;
      _error = null;
    });
    final perm = await Geolocator.checkPermission();
    if (perm != LocationPermission.whileInUse &&
        perm != LocationPermission.always) {
      if (mounted && seq == _loadSeq) {
        setState(() => _loc = _LocState.noPermission);
      }
      return;
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      if (mounted && seq == _loadSeq) {
        setState(() => _loc = _LocState.serviceOff);
      }
      return;
    }
    final pos = await _position();
    if (!mounted || seq != _loadSeq) return;
    if (pos == null) {
      setState(() => _loc = _LocState.failed);
      return;
    }
    _lat = pos.lat;
    _lng = pos.lng;
    try {
      final cfg = await ref.read(appConfigProvider.future);
      final repo = ref.read(postRepositoryProvider);
      final counts = await repo.countNearby(pos.lat, pos.lng, cfg.nearbyRadiiM);
      final radius = Nearby.pickRadius(cfg.nearbyRadiiM, counts);
      final first = await repo.nearbyPosts(
        pos.lat,
        pos.lng,
        radius,
        count: Nearby.pageSize,
      );
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loc = _LocState.ready;
        _radius = radius;
        _posts
          ..clear()
          ..addAll(first);
        _noMore = first.length < Nearby.pageSize;
        ref.read(likesProvider.notifier).load([for (final p in first) p.id]);
      });
    } on AppException catch (e) {
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _loc = _LocState.ready;
        _error = e.message;
      });
    }
  }

  Future<({double lat, double lng})?> _position() async {
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: const Duration(seconds: 10),
        ),
      );
      await LocalStore.saveLastLocation(p.latitude, p.longitude);
      return (lat: p.latitude, lng: p.longitude);
    } catch (_) {
      try {
        final p = await Geolocator.getLastKnownPosition();
        if (p != null) return (lat: p.latitude, lng: p.longitude);
      } catch (_) {}
      return LocalStore.lastLocation();
    }
  }

  Future<void> _allowLocation() async {
    var perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      perm = await Geolocator.checkPermission();
    }
    if (mounted) _initNearby();
  }

  Future<void> _loadMore() async {
    final lat = _lat, lng = _lng, radius = _radius;
    if (_loading || _noMore || lat == null || lng == null || radius == null) {
      return;
    }
    if (_posts.isEmpty) return;
    final seq = _loadSeq;
    setState(() => _loading = true);
    try {
      final next = await ref
          .read(postRepositoryProvider)
          .nearbyPosts(
            lat,
            lng,
            radius,
            before: _posts.last.takenAt,
            count: Nearby.pageSize,
          );
      if (!mounted || seq != _loadSeq) return;
      setState(() {
        _posts.addAll(next);
        _noMore = next.length < Nearby.pageSize;
        ref.read(likesProvider.notifier).load([for (final p in next) p.id]);
        _loading = false;
      });
    } on AppException {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    ref.invalidate(myPostsProvider);
    await _initNearby();
  }

  Future<void> _openPost(PostDetail p) async {
    await context.push<bool>(Routes.postPath(p.id));
    // The post may have been reported away; drop it if it is gone.
    if (!mounted) return;
    try {
      final still = await ref.read(postRepositoryProvider).getPost(p.id);
      if (still == null && mounted) {
        setState(() => _posts.removeWhere((x) => x.id == p.id));
      }
    } on AppException {
      // keep it; network trouble
    }
  }

  void _onPageChanged(int i) {
    setState(() => _page = i);
    // pages: 0 = mine, 1..n = nearby posts
    if (i >= _posts.length - 2) _loadMore();
  }

  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final nearbyPages = _posts.isEmpty ? 1 : _posts.length + 1;
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            MdLogo(size: 32),
            SizedBox(width: 10),
            Text(S.appName, style: TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
        actions: const [NotificationBell(), SizedBox(width: 4)],
      ),
      floatingActionButton: _page == 0
          ? null
          : _ShutterButton(size: 64, onPressed: _openCamera),
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: PageView.builder(
          controller: _pages,
          scrollDirection: Axis.vertical,
          itemCount: 1 + nearbyPages,
          onPageChanged: _onPageChanged,
          itemBuilder: (context, i) {
            if (i == 0) {
              return _MyPage(
                onShutter: _openCamera,
                onSeeNearby: () => _pages.nextPage(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeOutCubic,
                ),
              );
            }
            if (_posts.isEmpty) return _statusPage();
            if (i - 1 < _posts.length) {
              final p = _posts[i - 1];
              return _NearbyCard(
                post: p,
                radius: _radius,
                onTap: () => _openPost(p),
              );
            }
            return _EndPage(loading: !_noMore);
          },
        ),
      ),
    );
  }

  Widget _statusPage() {
    switch (_loc) {
      case _LocState.locating:
        return const _Status(text: S.locating, busy: true);
      case _LocState.noPermission:
        return _Status(
          text: S.nearbyNeedLocation,
          action: S.allowLocation,
          onAction: _allowLocation,
        );
      case _LocState.serviceOff:
        return _Status(
          text: S.nearbyServiceOff,
          action: S.openSettings,
          onAction: () async {
            await Geolocator.openLocationSettings();
            if (mounted) _initNearby();
          },
        );
      case _LocState.failed:
        return _Status(
          text: S.locationUnavailable,
          action: S.retry,
          onAction: _initNearby,
        );
      case _LocState.ready:
        if (_error != null) {
          return _Status(text: _error!, action: S.retry, onAction: _initNearby);
        }
        return _Status(
          text: S.nearbyEmpty,
          icon: Icons.explore_outlined,
          action: S.shootNow,
          onAction: _openCamera,
          action2: S.openMap,
          onAction2: () => context.go(Routes.map),
        );
    }
  }
}

// -----------------------------------------------------------------------------
// Page 0: my latest photo (24 h) + shutter
// -----------------------------------------------------------------------------

class _MyPage extends ConsumerWidget {
  const _MyPage({required this.onShutter, required this.onSeeNearby});
  final VoidCallback onShutter;
  final VoidCallback onSeeNearby;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final mine = ref.watch(myPostsProvider);
    // Still loading the first time: a spinner, not "no photo yet".
    final loading = mine.isLoading && !mine.hasValue;
    final latest = mine.value?.firstOrNull;
    final showLatest =
        latest != null &&
        DateTime.now().difference(latest.takenAt) < const Duration(hours: 24);
    final repo = ref.watch(postRepositoryProvider);

    return LayoutBuilder(
      builder: (context, c) {
        // Leave room for the title, place line, shutter and hint.
        final side = math.max(
          120.0,
          math.min(c.maxWidth - 32, c.maxHeight - 250),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              const SizedBox(height: 8),
              SizedBox(
                width: side,
                child: Text(
                  showLatest
                      ? '${S.yourPhoto} · ${TimeFormat.relative(latest.takenAt)}'
                      : S.yourPhoto,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox.square(
                dimension: side,
                child: showLatest
                    ? InkWell(
                        borderRadius: BorderRadius.circular(32),
                        onTap: () => context.push(Routes.postPath(latest.id)),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(32),
                          child: PostImage(
                            fullUrl: repo.publicUrl(latest.fullPath),
                            thumbUrl: repo.publicUrl(latest.thumbPath),
                          ),
                        ),
                      )
                    : DecoratedBox(
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(32),
                        ),
                        child: Center(
                          child: loading
                              ? const CircularProgressIndicator()
                              : Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.photo_camera_outlined,
                                      size: 48,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      S.noPhotoToday,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                      ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: side,
                height: 24,
                child: showLatest
                    ? Row(
                        children: [
                          Icon(Icons.place, size: 18, color: scheme.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              latest.placeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (latest.isAnonymous)
                            Icon(
                              Icons.lock,
                              size: 16,
                              color: scheme.onSurfaceVariant,
                            ),
                        ],
                      )
                    : null,
              ),
              const Spacer(),
              _ShutterButton(onPressed: onShutter),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onSeeNearby,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 4,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.keyboard_arrow_up,
                        color: scheme.onSurfaceVariant,
                      ),
                      Text(
                        S.swipeUpNearby,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// One "Gần bạn" post per page
// -----------------------------------------------------------------------------

class _NearbyCard extends ConsumerWidget {
  const _NearbyCard({
    required this.post,
    required this.radius,
    required this.onTap,
  });
  final PostDetail post;
  final double? radius;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final repo = ref.watch(postRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final muted = TextStyle(color: scheme.onSurfaceVariant);

    return LayoutBuilder(
      builder: (context, c) {
        final side = math.max(
          120.0,
          math.min(c.maxWidth - 32, c.maxHeight - 230),
        );
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 8),
              SizedBox(
                width: side,
                child: Text(
                  radius == null
                      ? S.nearby
                      : '${S.nearby} · ${Nearby.radiusLabel(radius!)}',
                  style: text.titleMedium,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox.square(
                dimension: side,
                child: DoubleTapLike(
                  postId: post.id,
                  onTap: onTap,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(32),
                    child: PostImage(
                      fullUrl: repo.publicUrl(post.imagePath),
                      thumbUrl: repo.publicUrl(post.thumbPath),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              SizedBox(
                width: side + 12,
                child: Row(
                  children: [
                    LikeButton(postId: post.id, size: 24),
                    const SizedBox(width: 8),
                    InkWell(
                      borderRadius: BorderRadius.circular(24),
                      onTap: onTap,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.mode_comment_outlined, size: 22),
                            const SizedBox(width: 6),
                            Text(
                              '${post.commentCount ?? 0}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              SizedBox(
                width: side,
                child: InkWell(
                  onTap: onTap,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.place, size: 18, color: scheme.primary),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              post.placeLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: text.titleSmall,
                            ),
                          ),
                          if (post.distanceM != null)
                            Text(
                              ' · ${Nearby.formatDistance(post.distanceM!)}',
                              style: muted,
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(TimeFormat.relative(post.takenAt), style: muted),
                      if (post.caption.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          post.caption,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            post.isAnonymous
                                ? Icons.lock_outline
                                : Icons.person,
                            size: 16,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              authorLabel(post),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: muted,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _EndPage extends StatelessWidget {
  const _EndPage({required this.loading});
  final bool loading;

  @override
  Widget build(BuildContext context) => loading
      ? const Center(child: CircularProgressIndicator())
      : const _Status(text: S.nearbyEnd, icon: Icons.check_circle_outline);
}

class _Status extends StatelessWidget {
  const _Status({
    required this.text,
    this.action,
    this.onAction,
    this.busy = false,
    this.icon = Icons.location_on_outlined,
    this.action2,
    this.onAction2,
  });
  final String text;
  final String? action2;
  final VoidCallback? onAction2;
  final String? action;
  final VoidCallback? onAction;
  final bool busy;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (busy)
              const CircularProgressIndicator()
            else
              Icon(icon, size: 48, color: scheme.onSurfaceVariant),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            if (action != null) ...[
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(160, 48)),
                onPressed: onAction,
                child: Text(action!),
              ),
            ],
            if (action2 != null) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(160, 48),
                ),
                onPressed: onAction2,
                child: Text(action2!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Locket-style round shutter: an outer ring around a filled circle.
class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.onPressed, this.size = 88});
  final VoidCallback onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: S.takePhoto,
      child: PressScale(
        child: Container(
          width: size,
          height: size,
          padding: EdgeInsets.all(size * 0.07),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: scheme.secondary, width: size * 0.045),
            boxShadow: Ocean.glow(scheme.secondary, blur: size * 0.4),
          ),
          child: Material(
            color: scheme.secondary,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                tapHaptic();
                onPressed();
              },
              child: Icon(
                Icons.camera_alt_rounded,
                size: size * 0.39,
                color: scheme.onSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
