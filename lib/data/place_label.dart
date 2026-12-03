/// Builds a short place name from a Nominatim /reverse (jsonv2) response.
/// Pure function so it can be unit tested.
String buildPlaceLabel(Map<String, dynamic>? json, double lat, double lng) {
  final fallback = '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
  if (json == null) return fallback;

  final addr = (json['address'] as Map?)?.cast<String, dynamic>() ?? const {};
  String? pick(List<String> keys) {
    for (final k in keys) {
      final v = addr[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  final name =
      (json['name'] is String && (json['name'] as String).trim().isNotEmpty)
      ? (json['name'] as String).trim()
      : null;
  final road = pick(['road', 'pedestrian', 'footway']);
  final house = pick(['house_number']);
  final ward = pick([
    'quarter',
    'suburb',
    'neighbourhood',
    'village',
    'hamlet',
  ]);
  final district = pick(['city_district', 'district', 'county', 'town']);
  final city = pick(['city', 'state', 'province']);

  final area = [ward, district ?? city].whereType<String>().join(', ');

  String label;
  if (name != null && name != road) {
    label = area.isEmpty ? name : '$name, ${district ?? ward ?? city}';
  } else if (road != null) {
    final street = house != null ? '$house $road' : road;
    label = district != null ? '$street, $district' : street;
  } else if (area.isNotEmpty) {
    label = area;
  } else {
    return fallback;
  }
  return truncateLabel(label);
}

/// Keeps a label within the 80-character limit.
String truncateLabel(String s, [int max = 80]) {
  final t = s.trim();
  if (t.length <= max) return t;
  return '${t.substring(0, max - 1).trimRight()}…';
}
