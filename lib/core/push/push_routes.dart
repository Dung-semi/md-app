import '../router/app_router.dart';

/// Where a push / bell item should open (SPEC 11). Pure: unit-tested.
String? routeForPush(Map<String, dynamic> data) {
  final type = data['type'] as String?;
  final ref = data['ref_id'] as String?;
  switch (type) {
    case 'message':
      return ref == null ? Routes.chat : Routes.chatPath(ref);
    case 'comment':
      return ref == null ? null : Routes.postPath(ref);
    case 'friend_request':
      return Routes.friends;
    case 'friend_accepted':
      return ref == null ? Routes.friends : Routes.userPath(ref);
  }
  return null;
}

/// The chat currently on screen, so its own pushes are not shown (SPEC 11).
class ActiveChat {
  ActiveChat._();
  static String? userId;
}

/// True if a foreground push should be shown as a local notification.
bool shouldShowForeground(Map<String, dynamic> data, String? activeChatUserId) {
  if (data['type'] == 'message' &&
      activeChatUserId != null &&
      data['ref_id'] == activeChatUserId) {
    return false;
  }
  return true;
}
