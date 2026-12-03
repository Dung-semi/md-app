import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre_gl/maplibre_gl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/router/app_router.dart';
import '../../core/strings.dart';
import '../../data/auth_repository.dart';
import '../../data/local_store.dart';
import '../../data/post_repository.dart';
import '../../data/providers.dart';
import 'map_focus.dart';

/// Tab Bản đồ (SPEC 6.4): clustered pins, search, my location.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  static const _source = 'posts';
  static const _clusterLayer = 'clusters';
  static const _countLayer = 'cluster-count';
  static const _pinLayer = 'pins';

  MapLibreMapController? _map;
  bool _styleReady = false;
  CameraPosition? _initialCamera;
  bool _hasLocPerm = false;
  bool _friendsOnly = false;
  Timer? _debounce;
  int _loadSeq = 0;
  Map<String, MapPin> _pins = {};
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
    _map?.onFeatureTapped.remove(_onFeatureTap);
    super.dispose();
  }

  // ---------------------------------------------------------------- setup
  Future<void> _prepare() async {
    final last = await LocalStore.lastLocation();
    if (!mounted) return;
    setState(() {
      _initialCamera = last != null
          ? CameraPosition(target: LatLng(last.lat, last.lng), zoom: 14)
          : const CameraPosition(
              target: LatLng(defaultMapLat, defaultMapLng),
              zoom: 12,
            );
    });
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (!mounted) return;
    final granted =
        perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
    setState(() => _hasLocPerm = granted);
    if (granted && _pendingFocus == null) {
      final pos = await _currentPosition();
      if (pos != null && mounted && _pendingFocus == null) {
        _moveTo(pos.latitude, pos.longitude, 15);
      }
    }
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
      return Geolocator.getLastKnownPosition().catchError((_) => null);
    }
  }

  void _onMapCreated(MapLibreMapController c) {
    _map = c;
    c.onFeatureTapped.add(_onFeatureTap);
  }

  Future<void> _onStyleLoaded() async {
    final c = _map;
    if (c == null) return;
    try {
      await c.addSource(
        _source,
        const GeojsonSourceProperties(
          data: {'type': 'FeatureCollection', 'features': []},
          cluster: true,
          clusterRadius: 50,
          clusterMaxZoom: 16,
        ),
      );
      await c.addCircleLayer(
        _source,
        _clusterLayer,
        const CircleLayerProperties(
          circleColor: '#2F6BFF',
          circleRadius: [
            'step',
            ['get', 'point_count'],
            18,
            10,
            22,
            50,
            28,
          ],
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 2,
          circleOpacity: 0.92,
        ),
        filter: ['has', 'point_count'],
      );
      await c.addSymbolLayer(
        _source,
        _countLayer,
        const SymbolLayerProperties(
          textField: ['get', 'point_count_abbreviated'],
          textFont: ['Noto Sans Bold'],
          textSize: 13,
          textColor: '#FFFFFF',
          textAllowOverlap: true,
          textIgnorePlacement: true,
        ),
        filter: ['has', 'point_count'],
        enableInteraction: false,
      );
      await c.addCircleLayer(
        _source,
        _pinLayer,
        const CircleLayerProperties(
          circleColor: '#FF8A3D',
          circleRadius: 9,
          circleStrokeColor: '#FFFFFF',
          circleStrokeWidth: 2.5,
        ),
        filter: [
          '!',
          ['has', 'point_count'],
        ],
      );
      _styleReady = true;
    } catch (_) {
      // Layers already exist (style reloaded) — keep going.
      _styleReady = true;
    }
    final f = _pendingFocus;
    if (f != null) {
      _pendingFocus = null;
      _moveTo(f.lat, f.lng, f.zoom);
    }
    _loadPins();
  }

  // ---------------------------------------------------------------- pins
  void _scheduleLoad() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _loadPins);
  }

  Future<void> _loadPins() async {
    final c = _map;
    if (c == null || !_styleReady) return;
    final seq = ++_loadSeq;
    try {
      final b = await c.getVisibleRegion();
      final pins = await ref
          .read(postRepositoryProvider)
          .postsInBbox(
            minLat: b.southwest.latitude,
            minLng: b.southwest.longitude,
            maxLat: b.northeast.latitude,
            maxLng: b.northeast.longitude,
            friendsOnly: _friendsOnly,
          );
      if (seq != _loadSeq || !mounted) return;
      _pins = {for (final p in pins) p.id: p};
      await c.setGeoJsonSource(_source, {
        'type': 'FeatureCollection',
        'features': [
          for (final p in pins)
            {
              'type': 'Feature',
              'id': p.id,
              'properties': {'pid': p.id},
              'geometry': {
                'type': 'Point',
                'coordinates': [p.lng, p.lat],
              },
            },
        ],
      });
      _lastLoadFailed = false;
    } on AppException catch (e) {
      if (!mounted || _lastLoadFailed) return;
      _lastLoadFailed = true; // show the error once, not on every pan
      _snack(e.message);
    } catch (_) {}
  }

  void _onFeatureTap(
    math.Point<double> point,
    LatLng latLng,
    String id,
    String layerId,
    Annotation? annotation,
  ) {
    if (layerId == _clusterLayer) {
      final zoom = _map?.cameraPosition?.zoom ?? 12;
      _map?.animateCamera(
        CameraUpdate.newLatLngZoom(latLng, math.min(zoom + 2, 18)),
      );
      return;
    }
    if (layerId != _pinLayer) return;
    // Prefer the pin's exact coordinates; fall back to the nearest pin.
    MapPin? pin = _pins[id];
    if (pin == null && _pins.isNotEmpty) {
      double best = double.infinity;
      for (final p in _pins.values) {
        final d =
            math.pow(p.lat - latLng.latitude, 2) +
            math.pow(p.lng - latLng.longitude, 2);
        if (d < best) {
          best = d.toDouble();
          pin = p;
        }
      }
    }
    final lat = pin?.lat ?? latLng.latitude;
    final lng = pin?.lng ?? latLng.longitude;
    context.push(Routes.placePath(lat, lng));
  }

  void _moveTo(double lat, double lng, double zoom) {
    final c = _map;
    if (c == null) {
      _pendingFocus = MapFocus(lat, lng, zoom: zoom);
      return;
    }
    c.animateCamera(CameraUpdate.newLatLngZoom(LatLng(lat, lng), zoom));
  }

  Future<void> _goToMyLocation() async {
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.deniedForever) {
      await Geolocator.openAppSettings();
      return;
    }
    final granted =
        perm == LocationPermission.whileInUse ||
        perm == LocationPermission.always;
    if (!mounted) return;
    setState(() => _hasLocPerm = granted);
    if (!granted) return;
    final pos = await _currentPosition();
    if (!mounted) return;
    if (pos == null) {
      _snack(S.locationUnavailable);
      return;
    }
    _moveTo(pos.latitude, pos.longitude, 16);
  }

  void _setFriendsOnly(bool v) {
    setState(() => _friendsOnly = v);
    if (v) _snack(S.friendsFilterSoon);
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
    final c = _map;
    if (c == null) return;
    final bb = hit.bbox;
    // Fit Nominatim boxes up to ~city size; otherwise zoom on the point.
    if (bb != null &&
        (bb[2] - bb[0]).abs() < 0.5 &&
        (bb[3] - bb[1]).abs() < 0.5) {
      c.animateCamera(
        CameraUpdate.newLatLngBounds(
          LatLngBounds(
            southwest: LatLng(bb[0], bb[1]),
            northeast: LatLng(bb[2], bb[3]),
          ),
          left: 48,
          top: 180,
          right: 48,
          bottom: 48,
        ),
      );
    } else {
      c.animateCamera(CameraUpdate.newLatLngZoom(LatLng(hit.lat, hit.lng), 17));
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

    final cfg = ref.watch(appConfigProvider);
    final scheme = Theme.of(context).colorScheme;
    final camera = _initialCamera;

    return Scaffold(
      body: (cfg.isLoading || camera == null)
          ? const Center(child: CircularProgressIndicator())
          : Stack(
              children: [
                MapLibreMap(
                  // TextureView keeps the map inside Flutter's layer tree, so
                  // the search bar and buttons can sit on top of it.
                  androidView: const AndroidMapView(
                    surface: AndroidMapSurface.textureView,
                  ),
                  gestureRecognizers: {
                    Factory<OneSequenceGestureRecognizer>(
                      EagerGestureRecognizer.new,
                    ),
                  },
                  styleString:
                      cfg.value?.mapStyleUrl ??
                      'https://tiles.openfreemap.org/styles/liberty',
                  initialCameraPosition: _pendingFocus != null
                      ? CameraPosition(
                          target: LatLng(
                            _pendingFocus!.lat,
                            _pendingFocus!.lng,
                          ),
                          zoom: _pendingFocus!.zoom,
                        )
                      : camera,
                  onMapCreated: _onMapCreated,
                  onStyleLoadedCallback: _onStyleLoaded,
                  onCameraIdle: _scheduleLoad,
                  onMapClick: (_, _) {
                    _searchFocus.unfocus();
                    if (_results != null) setState(() => _results = null);
                  },
                  trackCameraPosition: true,
                  myLocationEnabled: _hasLocPerm,
                  tiltGesturesEnabled: false,
                  compassEnabled: true,
                  logoEnabled: false,
                  attributionEnabled: true,
                  attributionButtonPosition:
                      AttributionButtonPosition.bottomLeft,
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
                              showSelectedIcon: false,
                              segments: const [
                                ButtonSegment(
                                  value: false,
                                  label: Text(S.filterAll),
                                ),
                                ButtonSegment(
                                  value: true,
                                  label: Text(S.filterFriends),
                                ),
                              ],
                              selected: {_friendsOnly},
                              onSelectionChanged: (s) =>
                                  _setFriendsOnly(s.first),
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      margin: const EdgeInsets.only(left: 28),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.8),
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
