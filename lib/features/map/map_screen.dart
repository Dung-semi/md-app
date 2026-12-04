import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vector_map_tiles/vector_map_tiles.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/auth_repository.dart';
import '../../data/local_store.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import 'map_focus.dart';

/// Map style (OpenFreeMap vector tiles), loaded once per app run.
final mapStyleProvider = FutureProvider<Style>((ref) async {
  final cfg = await ref.watch(appConfigProvider.future);
  return StyleReader(uri: cfg.mapStyleUrl).read();
});

/// Tab Bản đồ (SPEC 6.4). Pure-Flutter map (flutter_map + vector tiles):
/// MapLibre's Android platform view froze or hid our widgets on the test
/// phone, so no platform view is used here.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  final _map = MapController();
  bool _mapReady = false;
  LatLng? _initialCenter;
  double _initialZoom = 12;
  LatLng? _me;
  bool _friendsOnly = false;
  Timer? _debounce;
  int _loadSeq = 0;
  List<MapPin> _pins = const [];
  MapFocus? _pendingFocus;
  bool _lastLoadFailed = false;

  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  bool _searching = false;
  _SearchResults? _results;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _map.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- setup
  Future<void> _prepare() async {
    final last = await LocalStore.lastLocation();
    if (!mounted) return;
    setState(() {
      if (last != null) {
        _initialCenter = LatLng(last.lat, last.lng);
        _initialZoom = 14;
      } else {
        _initialCenter = const LatLng(defaultMapLat, defaultMapLng);
        _initialZoom = 12;
      }
    });
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm != LocationPermission.whileInUse &&
        perm != LocationPermission.always) {
      return;
    }
    final pos = await _currentPosition();
    if (pos == null || !mounted) return;
    setState(() => _me = LatLng(pos.latitude, pos.longitude));
    if (_pendingFocus == null) _moveTo(pos.latitude, pos.longitude, 15);
  }

  Future<Position?> _currentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return null;
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: AndroidSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 10),
        ),
      );
      LocalStore.saveLastLocation(pos.latitude, pos.longitude);
      return pos;
    } catch (_) {
      try {
        return await Geolocator.getLastKnownPosition();
      } catch (_) {
        return null;
      }
    }
  }

  void _onMapReady() {
    _mapReady = true;
    final f = _pendingFocus;
    if (f != null) {
      _pendingFocus = null;
      _moveTo(f.lat, f.lng, f.zoom);
    }
    _loadPins();
  }

  void _moveTo(double lat, double lng, double zoom) {
    if (!_mapReady) {
      _pendingFocus = MapFocus(lat, lng, zoom: zoom);
      return;
    }
    _map.move(LatLng(lat, lng), zoom);
    _scheduleLoad();
  }

  // ---------------------------------------------------------------- pins
  void _scheduleLoad() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _loadPins);
  }

  Future<void> _loadPins() async {
    if (!_mapReady) return;
    final seq = ++_loadSeq;
    final b = _map.camera.visibleBounds;
    try {
      final pins = await ref
          .read(postRepositoryProvider)
          .postsInBbox(
            minLat: b.south,
            minLng: b.west,
            maxLat: b.north,
            maxLng: b.east,
            friendsOnly: _friendsOnly,
          );
      if (seq != _loadSeq || !mounted) return;
      setState(() => _pins = pins);
      _lastLoadFailed = false;
    } on AppException catch (e) {
      if (!mounted || _lastLoadFailed) return;
      _lastLoadFailed = true; // show the error once, not on every pan
      _snack(e.message);
    }
  }

  void _openPin(MapPin p) => context.push(Routes.placePath(p.lat, p.lng));

  Future<void> _goToMyLocation() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    if (perm != LocationPermission.whileInUse &&
        perm != LocationPermission.always) {
      return;
    }
    final pos = await _currentPosition();
    if (!mounted) return;
    if (pos == null) {
      _snack(S.locationUnavailable);
      return;
    }
    setState(() => _me = LatLng(pos.latitude, pos.longitude));
    _moveTo(pos.latitude, pos.longitude, 16);
  }

  void _setFriendsOnly(bool v) {
    setState(() => _friendsOnly = v);
    if (v) _snack(S.friendsFilterOn);
    _loadPins();
  }

  // -------------------------------------------------------------- search
  Future<void> _search() async {
    final q = _searchCtrl.text.trim();
    if (q.length < 2) {
      _snack(S.searchTooShort);
      return;
    }
    _searchFocus.unfocus();
    setState(() {
      _searching = true;
      _results = null;
    });
    List<PlaceHit> md = const [];
    List<PlaceHit> geo = const [];
    bool geoFailed = false;
    await Future.wait([
      () async {
        try {
          md = await ref.read(postRepositoryProvider).searchPlaceLabels(q);
        } catch (_) {}
      }(),
      () async {
        try {
          final g = await ref.read(geocoderProvider.future);
          geo = await g.search(q);
        } catch (_) {
          geoFailed = true;
        }
      }(),
    ]);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _results = _SearchResults(md: md, geo: geo, geoFailed: geoFailed);
    });
  }

  void _openHit(PlaceHit hit) {
    setState(() => _results = null);
    if (!_mapReady) return;
    final bb = hit.bbox;
    // Fit Nominatim boxes up to ~city size; otherwise zoom on the point.
    if (bb != null &&
        (bb[2] - bb[0]).abs() < 0.5 &&
        (bb[3] - bb[1]).abs() < 0.5 &&
        (bb[2] - bb[0]).abs() > 0.0005) {
      _map.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(LatLng(bb[0], bb[1]), LatLng(bb[2], bb[3])),
          padding: const EdgeInsets.fromLTRB(48, 200, 48, 48),
          maxZoom: 18,
        ),
      );
      _scheduleLoad();
    } else {
      _moveTo(hit.lat, hit.lng, 17);
    }
  }

  void _snack(String msg) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  // ------------------------------------------------------------------ UI
  @override
  Widget build(BuildContext context) {
    ref.listen<MapFocus?>(mapFocusProvider, (_, f) {
      if (f == null) return;
      ref.read(mapFocusProvider.notifier).clear();
      _moveTo(f.lat, f.lng, f.zoom);
    });
    // A focus request made before this tab was first built.
    final early = ref.read(mapFocusProvider);
    if (early != null) {
      _pendingFocus ??= early;
      Future.microtask(() => ref.read(mapFocusProvider.notifier).clear());
    }

    final style = ref.watch(mapStyleProvider);
    final scheme = Theme.of(context).colorScheme;
    final center = _initialCenter;
    final repo = ref.watch(postRepositoryProvider);

    if (center == null || style.isLoading) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 16),
              Text(S.mapLoading),
            ],
          ),
        ),
      );
    }
    if (style.hasError) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(S.errNetwork),
              TextButton(
                onPressed: () => ref.invalidate(mapStyleProvider),
                child: const Text(S.retry),
              ),
            ],
          ),
        ),
      );
    }
    final s = style.requireValue;
    final focus = _pendingFocus;

    return Scaffold(
      body: Stack(
        children: [
          FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: focus != null
                  ? LatLng(focus.lat, focus.lng)
                  : center,
              initialZoom: focus?.zoom ?? _initialZoom,
              minZoom: 3,
              maxZoom: 19,
              backgroundColor: const Color(0xFFF8F4F0),
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
              ),
              onMapReady: _onMapReady,
              onPositionChanged: (_, hasGesture) => _scheduleLoad(),
              onTap: (_, _) {
                _searchFocus.unfocus();
                if (_results != null) setState(() => _results = null);
              },
            ),
            children: [
              VectorTileLayer(
                theme: s.theme,
                sprites: s.sprites,
                tileProviders: s.providers,
                maximumZoom: 19,
              ),
              if (_me != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _me!,
                      width: 22,
                      height: 22,
                      child: const _MyLocationDot(),
                    ),
                  ],
                ),
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  maxClusterRadius: 60,
                  size: const Size(46, 46),
                  disableClusteringAtZoom: 18,
                  zoomToBoundsOnClick: true,
                  spiderfyCluster: false,
                  showPolygon: false,
                  padding: const EdgeInsets.all(60),
                  markers: [
                    for (final p in _pins)
                      Marker(
                        key: ValueKey(p.id),
                        point: LatLng(p.lat, p.lng),
                        width: 46,
                        height: 46,
                        child: GestureDetector(
                          onTap: () => _openPin(p),
                          child: PhotoPin(url: repo.publicUrl(p.thumbPath)),
                        ),
                      ),
                  ],
                  builder: (context, markers) =>
                      _ClusterBubble(count: markers.length),
                ),
              ),
            ],
          ),
          // Keeps the status bar readable over the light map.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top + 16,
            child: const IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x99000000), Color(0x00000000)],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SearchBar(
                    controller: _searchCtrl,
                    focusNode: _searchFocus,
                    busy: _searching,
                    onSearch: _search,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Material(
                      color: scheme.surface,
                      elevation: 2,
                      borderRadius: BorderRadius.circular(20),
                      child: SegmentedButton<bool>(
                        style: SegmentedButton.styleFrom(
                          selectedBackgroundColor: scheme.primary,
                          selectedForegroundColor: scheme.onPrimary,
                        ),
                        segments: const [
                          ButtonSegment(value: false, label: Text(S.filterAll)),
                          ButtonSegment(
                            value: true,
                            label: Text(S.filterFriends),
                          ),
                        ],
                        selected: {_friendsOnly},
                        onSelectionChanged: (v) => _setFriendsOnly(v.first),
                      ),
                    ),
                  ),
                  if (_results != null)
                    Flexible(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _ResultsPanel(
                          results: _results!,
                          onTap: _openHit,
                          onClose: () => setState(() => _results = null),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 8,
            bottom: 8,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.85),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Text(
                  S.mapAttribution,
                  style: TextStyle(fontSize: 10, color: Colors.black87),
                ),
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 24,
            child: FloatingActionButton(
              heroTag: 'my-location',
              tooltip: S.myLocation,
              onPressed: _goToMyLocation,
              child: const Icon(Icons.my_location),
            ),
          ),
        ],
      ),
    );
  }
}

class PhotoPin extends StatelessWidget {
  const PhotoPin({super.key, required this.url});
  final String url;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.accent,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: ClipOval(
        child: CachedNetworkImage(
          imageUrl: url,
          fit: BoxFit.cover,
          memCacheWidth: 120,
          placeholder: (_, _) => const ColoredBox(color: AppColors.accent),
          errorWidget: (_, _, _) => const ColoredBox(color: AppColors.accent),
        ),
      ),
    );
  }
}

class _ClusterBubble extends StatelessWidget {
  const _ClusterBubble({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.primary,
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Text(
        count > 99 ? '99+' : '$count',
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF1A73E8),
        border: Border.all(color: Colors.white, width: 3),
        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
      ),
    );
  }
}

class _SearchResults {
  const _SearchResults({
    required this.md,
    required this.geo,
    required this.geoFailed,
  });
  final List<PlaceHit> md;
  final List<PlaceHit> geo;
  final bool geoFailed;
}

class _SearchBar extends StatelessWidget {
  const _SearchBar({
    required this.controller,
    required this.focusNode,
    required this.busy,
    required this.onSearch,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool busy;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(28),
      color: Theme.of(context).colorScheme.surface,
      child: Row(
        children: [
          const SizedBox(width: 16),
          const Icon(Icons.search),
          const SizedBox(width: 8),
          Expanded(
            // No suggestions while typing (Nominatim policy): search only on
            // the button or the keyboard's search key.
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => onSearch(),
              decoration: const InputDecoration(
                hintText: S.searchPlaceHint,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(6),
            child: FilledButton(
              // The app theme makes FilledButton full-width (auth screens);
              // inside a Row that is an infinite width and breaks layout.
              style: FilledButton.styleFrom(minimumSize: const Size(64, 44)),
              onPressed: busy ? null : onSearch,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text(S.search),
            ),
          ),
        ],
      ),
    );
  }
}

class _ResultsPanel extends StatelessWidget {
  const _ResultsPanel({
    required this.results,
    required this.onTap,
    required this.onClose,
  });

  final _SearchResults results;
  final ValueChanged<PlaceHit> onTap;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final empty = results.md.isEmpty && results.geo.isEmpty;

    Widget header(String title) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(
        title,
        style: text.labelLarge?.copyWith(color: scheme.primary),
      ),
    );

    return Material(
      elevation: 3,
      borderRadius: BorderRadius.circular(16),
      color: scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              icon: const Icon(Icons.close),
              onPressed: onClose,
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 8),
              children: [
                if (empty && !results.geoFailed)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(S.noResults),
                  ),
                if (results.md.isNotEmpty) ...[
                  header(S.inMd),
                  for (final h in results.md)
                    ListTile(
                      leading: const Icon(Icons.photo_library_outlined),
                      title: Text(h.label),
                      subtitle: Text(S.photoCount(h.postCount ?? 0)),
                      onTap: () => onTap(h),
                    ),
                ],
                if (results.geo.isNotEmpty) ...[
                  header(S.places),
                  for (final h in results.geo)
                    ListTile(
                      leading: const Icon(Icons.place_outlined),
                      title: Text(h.label),
                      subtitle: h.subtitle == null
                          ? null
                          : Text(
                              h.subtitle!,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                      onTap: () => onTap(h),
                    ),
                ],
                if (results.geoFailed)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      S.geocoderFailed,
                      style: TextStyle(color: scheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
