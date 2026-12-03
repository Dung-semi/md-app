import 'package:flutter_test/flutter_test.dart';
import 'package:md/data/post_repository.dart';

void main() {
  const none = LikeState(count: 3, likedByMe: false);
  const mine = LikeState(count: 4, likedByMe: true);

  test('liking adds one', () {
    final s = none.toggled(true);
    expect(s.count, 4);
    expect(s.likedByMe, isTrue);
  });
  test('unliking removes one', () {
    final s = mine.toggled(false);
    expect(s.count, 3);
    expect(s.likedByMe, isFalse);
  });
  test('same state changes nothing (double-tap twice)', () {
    expect(mine.toggled(true).count, 4);
    expect(none.toggled(false).count, 3);
  });
  test('never below zero', () {
    expect(const LikeState(count: 0, likedByMe: true).toggled(false).count, 0);
  });
  test('parses RPC row', () {
    final s = LikeState.fromMap({'like_count': 7, 'liked_by_me': true});
    expect(s.count, 7);
    expect(s.likedByMe, isTrue);
  });
}
