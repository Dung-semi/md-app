import 'package:flutter_test/flutter_test.dart';
import 'package:md/data/geocoder.dart';

void main() {
  group('parseNominatimSearch', () {
    test('parses name, coordinates and reorders bbox', () {
      final hits = parseNominatimSearch([
        {
          'lat': '21.0287',
          'lon': '105.8522',
          'name': 'Hồ Hoàn Kiếm',
          'display_name': 'Hồ Hoàn Kiếm, Phường Hoàn Kiếm, Hà Nội, Việt Nam',
          'boundingbox': ['21.0250', '21.0330', '105.8500', '105.8545'],
        },
      ]);
      expect(hits, hasLength(1));
      final h = hits.first;
      expect(h.label, 'Hồ Hoàn Kiếm');
      expect(h.lat, closeTo(21.0287, 1e-9));
      expect(h.lng, closeTo(105.8522, 1e-9));
      expect(h.bbox, [21.0250, 105.8500, 21.0330, 105.8545]); // S, W, N, E
    });

    test('falls back to first part of display_name', () {
      final hits = parseNominatimSearch([
        {
          'lat': '10',
          'lon': '106',
          'name': '',
          'display_name': 'Chợ Bến Thành, Quận 1',
        },
      ]);
      expect(hits.single.label, 'Chợ Bến Thành');
      expect(hits.single.bbox, isNull);
    });

    test('skips broken items and non-list input', () {
      expect(parseNominatimSearch({'error': 'x'}), isEmpty);
      expect(
        parseNominatimSearch([
          {'lat': 'x', 'lon': '1', 'display_name': 'a'},
          'junk',
        ]),
        isEmpty,
      );
    });
  });
}
