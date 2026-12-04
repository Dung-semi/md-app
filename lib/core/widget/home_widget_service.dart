import 'package:home_widget/home_widget.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../data/app_config_repository.dart';
import '../../data/local_store.dart';
import '../../data/post_repository.dart';
import '../utils/nearby.dart';
import 'widget_pick.dart';

/// Fills the home-screen widget (SPEC 10). Runs in the app (on open, after
/// posting, on sign-out) and in the workmanager background task (~30 min).
///
/// Uses only the saved session and the last location saved on the device;
/// never asks for location in the background.
class HomeWidgetService {
  const HomeWidgetService._();

  static const androidName = 'MdWidgetProvider';

  static const _kMode = 'widget_mode';
  static const _kPostId = 'widget_post_id';
  static const _kCaption = 'widget_caption';
  static const _kPhoto = 'widget_photo';
  static const _kPhotoOf = 'widget_photo_of'; // post id the saved file is for
  static const _kRotation = 'widget_rotation';

  /// Recomputes and redraws the widget. Returns false if nothing changed
  /// because of a network problem (the widget keeps its last content).
  static Future<bool> refresh(SupabaseClient client) async {
    try {
      final signedIn = await _ensureSession(client);
      if (signedIn == null) return false; // offline: keep what is shown
      if (!signedIn) {
        await _show(const WidgetChoice(WidgetMode.signedOut));
        return true;
      }

      final repo = PostRepository(client);
      final mine = await repo.myPosts(count: 5);
      final latest = mine.where((p) => !p.isHidden).firstOrNull;

      final now = DateTime.now();
      var nearby = <WidgetPhoto>[];
      final ownFresh =
          latest != null &&
          now.toUtc().difference(latest.takenAt.toUtc()) < WidgetPick.ownWindow;
      if (!ownFresh) {
        final loc = await LocalStore.lastLocation();
        if (loc != null) {
          final cfg = await AppConfigRepository(client).load();
          final counts = await repo.countNearby(
            loc.lat,
            loc.lng,
            cfg.nearbyRadiiM,
          );
          final radius = Nearby.pickRadius(cfg.nearbyRadiiM, counts);
          final posts = await repo.nearbyPosts(
            loc.lat,
            loc.lng,
            radius,
            count: WidgetPick.maxNearby,
          );
          nearby = [
            for (final p in posts)
              WidgetPhoto(
                id: p.id,
                imagePath: p.imagePath,
                placeLabel: p.placeLabel,
                takenAt: p.takenAt,
              ),
          ];
        }
      }

      final prefs = await SharedPreferences.getInstance();
      final choice = WidgetPick.choose(
        now: now,
        signedIn: true,
        myLatest: latest == null
            ? null
            : WidgetPhoto(
                id: latest.id,
                imagePath: latest.fullPath,
                placeLabel: latest.placeLabel,
                takenAt: latest.takenAt,
              ),
        nearby: nearby,
        rotation: prefs.getInt(_kRotation) ?? 0,
      );
      final photo = choice.photo;
      if (photo != null && !await _download(repo, photo)) return false;
      await prefs.setInt(_kRotation, choice.nextRotation);
      await _show(choice);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Shows "Mở MD để đăng nhập lại" right away (used on sign-out).
  static Future<void> showSignedOut() async {
    try {
      await _show(const WidgetChoice(WidgetMode.signedOut));
    } catch (_) {}
  }

  /// true = usable session, false = signed out / refresh token rejected,
  /// null = could not tell (offline).
  static Future<bool?> _ensureSession(SupabaseClient client) async {
    final session = client.auth.currentSession;
    if (session == null) return false;
    if (!session.isExpired) return true;
    try {
      await client.auth.refreshSession();
      return client.auth.currentSession != null;
    } on AuthRetryableFetchException {
      return null;
    } on AuthApiException catch (e) {
      // Rate limited: the session may still be fine, try next time.
      return e.statusCode == '429' ? null : false;
    } on AuthException {
      return false;
    } catch (_) {
      return null;
    }
  }

  /// Saves the photo to widget storage unless it is already there.
  static Future<bool> _download(PostRepository repo, WidgetPhoto p) async {
    final saved = await HomeWidget.getWidgetData<String>(_kPhotoOf);
    final path = await HomeWidget.getWidgetData<String>(_kPhoto);
    if (saved == p.id && path != null) return true;
    final res = await http
        .get(Uri.parse(repo.publicUrl(p.imagePath)))
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200 || res.bodyBytes.isEmpty) return false;
    await HomeWidget.saveFile(_kPhoto, res.bodyBytes, extension: 'webp');
    await HomeWidget.saveWidgetData<String>(_kPhotoOf, p.id);
    return true;
  }

  static Future<void> _show(WidgetChoice c) async {
    await HomeWidget.saveWidgetData<String>(_kMode, c.mode.name);
    await HomeWidget.saveWidgetData<String>(_kPostId, c.photo?.id);
    await HomeWidget.saveWidgetData<String>(_kCaption, c.photo?.caption());
    await HomeWidget.updateWidget(androidName: androidName);
  }
}
