/// "Gần bạn" rules (SPEC 6.2).
class Nearby {
  const Nearby._();

  static const defaultRadiiM = <double>[1000, 3000, 10000, 30000, 100000];
  static const minPosts = 10;
  static const pageSize = 20;

  /// Smallest radius that has at least [minCount] posts; otherwise the
  /// largest radius (show whatever exists within it).
  static double pickRadius(
    List<double> radii,
    Map<double, int> counts, {
    int minCount = minPosts,
  }) {
    final sorted = [...radii]..sort();
    if (sorted.isEmpty) return defaultRadiiM.last;
    for (final r in sorted) {
      if ((counts[r] ?? 0) >= minCount) return r;
    }
    return sorted.last;
  }

  /// "80 m", "950 m", "1,2 km", "12 km" (Vietnamese decimal comma).
  static String formatDistance(double meters) {
    if (meters < 1000) {
      final m = (meters / 10).round() * 10;
      return '${m < 10 ? 10 : m} m';
    }
    final km = meters / 1000;
    if (km < 10) {
      final s = km.toStringAsFixed(1).replaceAll('.', ',');
      return '${s.endsWith(',0') ? s.substring(0, s.length - 2) : s} km';
    }
    return '${km.round()} km';
  }

  /// "trong 3 km"
  static String radiusLabel(double meters) => 'trong ${formatDistance(meters)}';
}
