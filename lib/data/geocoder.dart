import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'place_label.dart';
import 'post_repository.dart';

/// Nominatim client (CLAUDE.md rule 5): only called on explicit actions
/// (posting a photo, pressing "Tìm"), at most 1 request per second,
/// with our own User-Agent. Results are cached in memory.
class Geocoder {
  Geocoder({required this.baseUrl, http.Client? client})
    : _http = client ?? http.Client();

  static const userAgent = 'MDApp/1.0.0 (https://github.com/Dung-semi/md-app)';

  final String baseUrl;
  final http.Client _http;
  static DateTime _lastCall = DateTime.fromMillisecondsSinceEpoch(0);
  static Future<void> _queue = Future.value();
  static final Map<String, String> _reverseCache = {};

  /// Runs [task] no sooner than 1.1 s after the previous request.
  static Future<T> _throttled<T>(Future<T> Function() task) {
    final completer = Completer<T>();
    _queue = _queue.then((_) async {
      final wait =
          const Duration(milliseconds: 1100) -
          DateTime.now().difference(_lastCall);
      if (!wait.isNegative) await Future<void>.delayed(wait);
      _lastCall = DateTime.now();
      try {
        completer.complete(await task());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  static final Map<String, List<PlaceHit>> _searchCache = {};

  /// Nominatim /search, Vietnam first (only when the user presses "Tìm").
  /// Throws on network errors so the UI can say so.
  Future<List<PlaceHit>> search(String query) async {
    final q = query.trim();
    if (q.length < 2) return const [];
    final key = q.toLowerCase();
    final cached = _searchCache[key];
    if (cached != null) return cached;
    final uri = Uri.parse('$baseUrl/search').replace(
      queryParameters: {
        'format': 'jsonv2',
        'q': q,
        'countrycodes': 'vn',
        'accept-language': 'vi',
        'limit': '10',
      },
    );
    final res = await _throttled(
      () => _http
          .get(uri, headers: {'User-Agent': userAgent})
          .timeout(const Duration(seconds: 10)),
    );
    if (res.statusCode != 200) {
      throw http.ClientException('Nominatim ${res.statusCode}', uri);
    }
    final hits = parseNominatimSearch(jsonDecode(utf8.decode(res.bodyBytes)));
    _searchCache[key] = hits;
    return hits;
  }

  /// Short Vietnamese place name for a coordinate. Never throws: falls back
  /// to ward/district or the coordinates.
  Future<String> reverse(double lat, double lng) async {
    // ~11 m grid so repeated shots at the same spot reuse the answer.
    final key = '${lat.toStringAsFixed(4)},${lng.toStringAsFixed(4)}';
    final cached = _reverseCache[key];
    if (cached != null) return cached;
    try {
      final uri = Uri.parse('$baseUrl/reverse').replace(
        queryParameters: {
          'format': 'jsonv2',
          'lat': lat.toStringAsFixed(6),
          'lon': lng.toStringAsFixed(6),
          'zoom': '18',
          'addressdetails': '1',
          'accept-language': 'vi',
        },
      );
      final res = await _throttled(
        () => _http
            .get(uri, headers: {'User-Agent': userAgent})
            .timeout(const Duration(seconds: 8)),
      );
      if (res.statusCode != 200) return buildPlaceLabel(null, lat, lng);
      final json = jsonDecode(utf8.decode(res.bodyBytes));
      final label = buildPlaceLabel(
        json is Map<String, dynamic> && json['error'] == null ? json : null,
        lat,
        lng,
      );
      _reverseCache[key] = label;
      return label;
    } catch (_) {
      return buildPlaceLabel(null, lat, lng);
    }
  }
}

/// Parses a Nominatim jsonv2 /search response (pure, unit tested).
List<PlaceHit> parseNominatimSearch(Object? json) {
  if (json is! List) return const [];
  final out = <PlaceHit>[];
  for (final item in json) {
    if (item is! Map) continue;
    final lat = double.tryParse('${item['lat']}');
    final lng = double.tryParse('${item['lon']}');
    final display = (item['display_name'] as String?)?.trim() ?? '';
    if (lat == null || lng == null || display.isEmpty) continue;
    final name = (item['name'] as String?)?.trim();
    final label = (name != null && name.isNotEmpty)
        ? name
        : display.split(',').first.trim();
    List<double>? bbox;
    final bb = item['boundingbox'];
    if (bb is List && bb.length == 4) {
      final v = bb.map((e) => double.tryParse('$e')).toList();
      if (!v.contains(null)) {
        // Nominatim order: [south, north, west, east]
        bbox = [v[0]!, v[2]!, v[1]!, v[3]!];
      }
    }
    out.add(
      PlaceHit(label: label, subtitle: display, lat: lat, lng: lng, bbox: bbox),
    );
  }
  return out;
}
