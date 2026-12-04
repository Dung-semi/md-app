import 'package:flutter_test/flutter_test.dart';
import 'package:md/core/push/push_routes.dart';

void main() {
  test('routes for each push type', () {
    expect(routeForPush({'type': 'message', 'ref_id': 'u1'}), '/chat/u1');
    expect(routeForPush({'type': 'comment', 'ref_id': 'p1'}), '/post/p1');
    expect(
      routeForPush({'type': 'friend_request', 'ref_id': 'u2'}),
      '/friends',
    );
    expect(
      routeForPush({'type': 'friend_accepted', 'ref_id': 'u3'}),
      '/user/u3',
    );
    expect(routeForPush({'type': 'other'}), isNull);
    expect(routeForPush({}), isNull);
  });

  test('foreground: hide pushes for the chat that is open', () {
    final msg = {'type': 'message', 'ref_id': 'u1'};
    expect(shouldShowForeground(msg, 'u1'), isFalse);
    expect(shouldShowForeground(msg, 'u2'), isTrue);
    expect(shouldShowForeground(msg, null), isTrue);
    expect(
      shouldShowForeground({'type': 'comment', 'ref_id': 'u1'}, 'u1'),
      isTrue,
    );
  });
}
