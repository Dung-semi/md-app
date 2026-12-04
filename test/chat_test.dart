import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/utils/time_format.dart';
import 'package:md/data/message_repository.dart';

ChatMessage m(String id, int minute) => ChatMessage(
  id: id,
  fromMe: false,
  body: id,
  createdAt: DateTime.utc(2026, 12, 4, 3, minute),
);

void main() {
  group('mergeMessages', () {
    test('newest first, no duplicates', () {
      final r = mergeMessages([m('a', 1), m('b', 3)], [m('c', 2), m('b', 3)]);
      expect(r.map((x) => x.id), ['b', 'c', 'a']);
    });
    test('incoming replaces same id', () {
      final r = mergeMessages([m('a', 1)], [m('a', 5)]);
      expect(r.single.createdAt.minute, 5);
    });
  });

  group('chat time', () {
    // 2026-12-04 10:00 in Vietnam = 03:00 UTC
    final now = DateTime.utc(2026, 12, 4, 3);
    test('today shows clock', () {
      expect(
        TimeFormat.chatListTime(DateTime.utc(2026, 12, 4, 1, 5), now: now),
        '08:05',
      );
      expect(
        TimeFormat.dayLabel(DateTime.utc(2026, 12, 4, 1), now: now),
        'Hôm nay',
      );
    });
    test('Vietnam midnight boundary', () {
      // 16:59 UTC on Dec 3 = 23:59 Dec 3 in Vietnam -> yesterday
      final t = DateTime.utc(2026, 12, 3, 16, 59);
      expect(TimeFormat.chatListTime(t, now: now), 'Hôm qua');
      // 17:00 UTC on Dec 3 = 00:00 Dec 4 in Vietnam -> today
      expect(TimeFormat.sameDay(DateTime.utc(2026, 12, 3, 17), now), isTrue);
      expect(TimeFormat.sameDay(t, now), isFalse);
    });
    test('older dates', () {
      expect(
        TimeFormat.chatListTime(DateTime.utc(2026, 11, 20, 3), now: now),
        '20/11',
      );
      expect(
        TimeFormat.chatListTime(DateTime.utc(2025, 11, 20, 3), now: now),
        '20/11/2025',
      );
      expect(
        TimeFormat.dayLabel(DateTime.utc(2026, 11, 20, 3), now: now),
        '20/11/2026',
      );
    });
  });
}
