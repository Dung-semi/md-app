import 'package:shared_preferences/shared_preferences.dart';

/// Small on-device settings (no secrets here).
class LocalStore {
  static const _kLastLat = 'last_lat';
  static const _kLastLng = 'last_lng';
  static const _kLastAt = 'last_loc_at';
  static const _kLocationNoticeSeen = 'location_notice_seen';
  static const _kWelcomeSeen = 'welcome_seen';

  /// Saves the last known location (used later by "Gần bạn" and the widget).
  static Future<void> saveLastLocation(double lat, double lng) async {
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kLastLat, lat);
    await p.setDouble(_kLastLng, lng);
    await p.setInt(_kLastAt, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<({double lat, double lng})?> lastLocation() async {
    final p = await SharedPreferences.getInstance();
    final lat = p.getDouble(_kLastLat);
    final lng = p.getDouble(_kLastLng);
    if (lat == null || lng == null) return null;
    return (lat: lat, lng: lng);
  }

  static Future<bool> welcomeSeen() async =>
      (await SharedPreferences.getInstance()).getBool(_kWelcomeSeen) ?? false;

  static Future<void> setWelcomeSeen() async =>
      (await SharedPreferences.getInstance()).setBool(_kWelcomeSeen, true);

  static Future<bool> locationNoticeSeen() async =>
      (await SharedPreferences.getInstance()).getBool(_kLocationNoticeSeen) ??
      false;

  static Future<void> setLocationNoticeSeen() async =>
      (await SharedPreferences.getInstance()).setBool(
        _kLocationNoticeSeen,
        true,
      );
}
