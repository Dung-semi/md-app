import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/widget/widget_pick.dart';

WidgetPhoto photo(String id, DateTime takenAt, {String place = 'Quán X'}) =>
    WidgetPhoto(
      id: id,
      imagePath: 'full/$id.webp',
      placeLabel: place,
      takenAt: takenAt,
    );

void main() {
  final now = DateTime.utc(2026, 12, 4, 12);
  final near = [
    for (var i = 0; i < 3; i++)
      photo('n$i', now.subtract(Duration(hours: 30 + i))),
  ];

  test('signed out wins over everything', () {
    final c = WidgetPick.choose(
      now: now,
      signedIn: false,
      myLatest: photo('m', now),
      nearby: near,
    );
    expect(c.mode, WidgetMode.signedOut);
    expect(c.photo, isNull);
  });

  test('own photo from the last 24 hours is shown first', () {
    final mine = photo('m', now.subtract(const Duration(hours: 23, minutes: 59)));
    final c = WidgetPick.choose(
      now: now,
      signedIn: true,
      myLatest: mine,
      nearby: near,
      rotation: 2,
    );
    expect(c.mode, WidgetMode.mine);
    expect(c.photo!.id, 'm');
  });

  test('own photo older than 24 hours falls back to nearby', () {
    final c = WidgetPick.choose(
      now: now,
      signedIn: true,
      myLatest: photo('m', now.subtract(const Duration(hours: 24))),
      nearby: near,
    );
    expect(c.mode, WidgetMode.nearby);
    expect(c.photo!.id, 'n0');
    expect(c.nextRotation, 1);
  });

  test('nearby cycles and wraps around', () {
    final ids = <String>[];
    var r = 0;
    for (var i = 0; i < 4; i++) {
      final c = WidgetPick.choose(
        now: now,
        signedIn: true,
        nearby: near,
        rotation: r,
      );
      ids.add(c.photo!.id);
      r = c.nextRotation;
    }
    expect(ids, ['n0', 'n1', 'n2', 'n0']);
  });

  test('rotation larger than the list (list shrank) still works', () {
    final c = WidgetPick.choose(
      now: now,
      signedIn: true,
      nearby: near,
      rotation: 17,
    );
    expect(c.photo!.id, 'n2');
    expect(c.nextRotation, 0);
  });

  test('only the first 20 nearby photos are used', () {
    final many = [for (var i = 0; i < 25; i++) photo('p$i', now)];
    final c = WidgetPick.choose(
      now: now,
      signedIn: true,
      nearby: many,
      rotation: 20,
    );
    expect(c.photo!.id, 'p0');
  });

  test('nothing to show gives empty', () {
    final c = WidgetPick.choose(now: now, signedIn: true);
    expect(c.mode, WidgetMode.empty);
  });

  test('caption is place and relative time', () {
    final p = photo('a', now.subtract(const Duration(hours: 2)), place: 'Hồ Gươm');
    expect(p.caption(now: now), 'Hồ Gươm · 2 giờ trước');
  });

  test('widget deep link round-trips to the post route', () {
    final uri = WidgetPick.postUri('abc-123');
    expect(uri.toString(), 'mdapp://post/abc-123');
    expect(WidgetPick.routeForUri(uri), '/post/abc-123');
    expect(WidgetPick.routeForUri(Uri.parse('mdapp://post/')), isNull);
    expect(WidgetPick.routeForUri(Uri.parse('https://post/abc')), isNull);
    expect(WidgetPick.routeForUri(null), isNull);
  });
}
