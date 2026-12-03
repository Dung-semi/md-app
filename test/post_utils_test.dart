import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/utils/post_rules.dart';
import 'package:md/core/utils/time_format.dart';
import 'package:md/data/place_label.dart';

void main() {
  group('TimeFormat.relative', () {
    final now = DateTime.utc(2026, 12, 3, 7, 0); // 14:00 in Vietnam

    test('seconds/minutes/hours', () {
      expect(
        TimeFormat.relative(
          now.subtract(const Duration(seconds: 30)),
          now: now,
        ),
        'vừa xong',
      );
      expect(
        TimeFormat.relative(now.subtract(const Duration(minutes: 5)), now: now),
        '5 phút trước',
      );
      expect(
        TimeFormat.relative(now.subtract(const Duration(hours: 2)), now: now),
        '2 giờ trước',
      );
    });

    test('yesterday uses Vietnam calendar day', () {
      // 25h ago -> 13:00 VN on Dec 2 -> yesterday
      expect(
        TimeFormat.relative(now.subtract(const Duration(hours: 25)), now: now),
        'hôm qua',
      );
    });

    test('days then dates', () {
      expect(
        TimeFormat.relative(now.subtract(const Duration(days: 3)), now: now),
        '3 ngày trước',
      );
      expect(
        TimeFormat.relative(DateTime.utc(2026, 11, 1, 3), now: now),
        '01/11',
      );
      expect(
        TimeFormat.relative(DateTime.utc(2025, 11, 1, 3), now: now),
        '01/11/2025',
      );
    });

    test('future clock skew counts as just now', () {
      expect(
        TimeFormat.relative(now.add(const Duration(seconds: 20)), now: now),
        'vừa xong',
      );
    });
  });

  group('TimeFormat full/month', () {
    test('full uses UTC+7', () {
      expect(
        TimeFormat.full(DateTime.utc(2026, 12, 3, 7, 32)),
        '14:32 03/12/2026',
      );
    });
    test('month boundary uses Vietnam time', () {
      // 18:00 UTC Nov 30 = 01:00 Dec 1 in Vietnam
      final t = DateTime.utc(2026, 11, 30, 18);
      expect(TimeFormat.monthLabel(t), 'Tháng 12/2026');
      expect(TimeFormat.monthKey(t), 202612);
    });
  });

  group('PostRules', () {
    final shot = DateTime(2026, 12, 3, 14, 0);
    test('15 minute freshness', () {
      expect(
        PostRules.isFresh(
          shot,
          now: shot.add(const Duration(minutes: 14, seconds: 59)),
        ),
        isTrue,
      );
      expect(
        PostRules.isFresh(
          shot,
          now: shot.add(const Duration(minutes: 15, seconds: 1)),
        ),
        isFalse,
      );
    });
    test('quality steps go down from 75', () {
      expect(PostRules.qualitySteps(), [75, 65, 55, 45, 35]);
    });
  });

  group('evaluateGps', () {
    GpsGate g({
      bool perm = true,
      bool svc = true,
      double? acc = 10,
      bool mock = false,
    }) => evaluateGps(
      hasPermission: perm,
      serviceEnabled: svc,
      accuracyM: acc,
      isMocked: mock,
      maxAccuracyM: 100,
    );

    test('order of checks', () {
      expect(g(perm: false), GpsGate.noPermission);
      expect(g(svc: false), GpsGate.serviceOff);
      expect(g(acc: null), GpsGate.waiting);
      expect(g(mock: true), GpsGate.mocked);
      expect(g(acc: 150), GpsGate.inaccurate);
      expect(g(acc: 100), GpsGate.ok);
    });
  });

  group('buildPlaceLabel', () {
    test('null response -> coordinates', () {
      expect(
        buildPlaceLabel(null, 10.776912, 106.700912),
        '10.77691, 106.70091',
      );
    });
    test('named POI with district', () {
      final j = {
        'name': 'Nhà thờ Đức Bà',
        'address': {
          'road': 'Công xã Paris',
          'suburb': 'Phường Bến Nghé',
          'city_district': 'Quận 1',
          'city': 'Thành phố Hồ Chí Minh',
        },
      };
      expect(buildPlaceLabel(j, 0, 0), 'Nhà thờ Đức Bà, Quận 1');
    });
    test('road with house number', () {
      final j = {
        'name': '',
        'address': {
          'house_number': '12',
          'road': 'Lê Lợi',
          'city_district': 'Quận 1',
        },
      };
      expect(buildPlaceLabel(j, 0, 0), '12 Lê Lợi, Quận 1');
    });
    test('only ward/district', () {
      final j = {
        'address': {'suburb': 'Phường X', 'city_district': 'Quận Y'},
      };
      expect(buildPlaceLabel(j, 0, 0), 'Phường X, Quận Y');
    });
    test('truncate to 80', () {
      final long = 'a' * 100;
      final r = truncateLabel(long);
      expect(r.length, 80);
      expect(r.endsWith('…'), isTrue);
    });
  });
}
