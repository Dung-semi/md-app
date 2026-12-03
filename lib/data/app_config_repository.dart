import 'package:supabase_flutter/supabase_flutter.dart';

/// Values from the `app_config` table, with safe defaults when offline.
class AppConfig {
  const AppConfig({
    this.geocoderBaseUrl = 'https://nominatim.openstreetmap.org',
    this.mapStyleUrl = 'https://tiles.openfreemap.org/styles/liberty',
    this.nsfwThreshold = 0.6,
    this.maxGpsAccuracyM = 100,
  });

  final String geocoderBaseUrl;
  final String mapStyleUrl;
  final double nsfwThreshold;
  final double maxGpsAccuracyM;

  factory AppConfig.fromRows(List<Map<String, dynamic>> rows) {
    final m = {for (final r in rows) r['key'] as String: r['value']};
    const d = AppConfig();
    double num0(String k, double def) =>
        m[k] is num ? (m[k] as num).toDouble() : def;
    String str(String k, String def) =>
        m[k] is String && (m[k] as String).isNotEmpty ? m[k] as String : def;
    return AppConfig(
      geocoderBaseUrl: str('geocoder_base_url', d.geocoderBaseUrl),
      mapStyleUrl: str('map_style_url', d.mapStyleUrl),
      nsfwThreshold: num0('nsfw_threshold', d.nsfwThreshold).clamp(0.0, 1.0),
      maxGpsAccuracyM: num0('max_gps_accuracy_m', d.maxGpsAccuracyM),
    );
  }
}

class AppConfigRepository {
  AppConfigRepository(this._client);
  final SupabaseClient _client;

  Future<AppConfig> load() async {
    try {
      final rows = await _client.from('app_config').select('key, value');
      return AppConfig.fromRows(List<Map<String, dynamic>>.from(rows));
    } catch (_) {
      return const AppConfig();
    }
  }
}
