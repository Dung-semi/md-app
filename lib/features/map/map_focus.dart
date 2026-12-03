import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A request to move the map tab to a point ("Xem trên bản đồ").
class MapFocus {
  const MapFocus(this.lat, this.lng, {this.zoom = 17});
  final double lat;
  final double lng;
  final double zoom;
}

class MapFocusNotifier extends Notifier<MapFocus?> {
  @override
  MapFocus? build() => null;

  void focus(MapFocus f) => state = f;
  void clear() => state = null;
}

final mapFocusProvider = NotifierProvider<MapFocusNotifier, MapFocus?>(
  MapFocusNotifier.new,
);

/// Ho Chi Minh City centre (SPEC 6.4 default).
const defaultMapLat = 10.7769;
const defaultMapLng = 106.7009;
