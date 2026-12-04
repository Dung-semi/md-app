import '../router/app_router.dart';
import '../utils/time_format.dart';

/// What the home-screen widget shows (SPEC 10).
enum WidgetMode {
  /// My own photo from the last 24 hours.
  mine,

  /// Someone else's photo near my last saved location (no author name).
  nearby,

  /// Nothing to show: "Mở MD để xem ảnh gần bạn".
  empty,

  /// Session gone: "Mở MD để đăng nhập lại".
  signedOut,
}

/// The few fields the widget needs from a post.
class WidgetPhoto {
  const WidgetPhoto({
    required this.id,
    required this.imagePath,
    required this.placeLabel,
    required this.takenAt,
  });

  final String id;

  /// Storage path of the image to download (full 1080 px, ≤200 KB).
  final String imagePath;
  final String placeLabel;
  final DateTime takenAt;

  /// "Quán X · 2 giờ trước"
  String caption({DateTime? now}) =>
      '$placeLabel · ${TimeFormat.relative(takenAt, now: now)}';
}

class WidgetChoice {
  const WidgetChoice(this.mode, {this.photo, this.nextRotation = 0});

  final WidgetMode mode;
  final WidgetPhoto? photo;

  /// Rotation index to store for the next refresh.
  final int nextRotation;
}

class WidgetPick {
  const WidgetPick._();

  static const ownWindow = Duration(hours: 24);
  static const maxNearby = 20;

  /// SPEC 10: own photo from the last 24 h → else the next nearby photo
  /// (cycling through up to 20) → else empty.
  static WidgetChoice choose({
    required DateTime now,
    required bool signedIn,
    WidgetPhoto? myLatest,
    List<WidgetPhoto> nearby = const [],
    int rotation = 0,
  }) {
    if (!signedIn) return const WidgetChoice(WidgetMode.signedOut);
    if (myLatest != null &&
        now.toUtc().difference(myLatest.takenAt.toUtc()) < ownWindow) {
      return WidgetChoice(WidgetMode.mine, photo: myLatest, nextRotation: 0);
    }
    final list = nearby.length > maxNearby
        ? nearby.sublist(0, maxNearby)
        : nearby;
    if (list.isEmpty) return const WidgetChoice(WidgetMode.empty);
    final i = rotation < 0 ? 0 : rotation % list.length;
    return WidgetChoice(
      WidgetMode.nearby,
      photo: list[i],
      nextRotation: (i + 1) % list.length,
    );
  }

  /// `mdapp://post/<id>` (SPEC 10).
  static Uri postUri(String id) => Uri(scheme: 'mdapp', host: 'post', path: id);

  /// Where a widget tap should open, or null (just open the app).
  static String? routeForUri(Uri? uri) {
    if (uri == null || uri.scheme != 'mdapp' || uri.host != 'post') {
      return null;
    }
    final segs = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (segs.length != 1) return null;
    return Routes.postPath(segs.first);
  }
}
