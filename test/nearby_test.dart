import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/utils/nearby.dart';

void main() {
  const radii = Nearby.defaultRadiiM;

  group('pickRadius', () {
    test('1 km when it already has 10 posts', () {
      expect(Nearby.pickRadius(radii, {1000: 10, 3000: 10}), 1000);
    });
    test('expands until 10 posts are found', () {
      expect(Nearby.pickRadius(radii, {1000: 2, 3000: 7, 10000: 10}), 10000);
    });
    test('falls back to the largest radius', () {
      expect(Nearby.pickRadius(radii, {1000: 0, 100000: 4}), 100000);
      expect(Nearby.pickRadius(radii, {}), 100000);
    });
    test('order of the config list does not matter', () {
      expect(Nearby.pickRadius([30000, 1000, 3000], {3000: 12}), 3000);
    });
    test('empty list uses default largest', () {
      expect(Nearby.pickRadius([], {}), 100000);
    });
  });

  group('formatDistance', () {
    test('meters rounded to 10', () {
      expect(Nearby.formatDistance(3), '10 m');
      expect(Nearby.formatDistance(84), '80 m');
      expect(Nearby.formatDistance(954), '950 m');
    });
    test('km with one decimal below 10 km', () {
      expect(Nearby.formatDistance(1234), '1,2 km');
      expect(Nearby.formatDistance(3000), '3 km');
    });
    test('whole km from 10 km', () {
      expect(Nearby.formatDistance(12400), '12 km');
    });
  });
}
