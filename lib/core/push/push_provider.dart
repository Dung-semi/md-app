import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../router/app_router.dart';
import 'push_service.dart';

/// One PushService for the app. Started by MainShell after sign-in.
final pushServiceProvider = Provider<PushService>((ref) {
  final service = PushService(
    ref.read(notificationRepositoryProvider),
    onOpen: (route) => ref.read(routerProvider).push(route),
    onReceived: (data) {
      if (data['type'] == 'message') {
        ref.invalidate(conversationsProvider);
      } else {
        ref.invalidate(notificationsProvider);
        if (data['type'] != 'comment') {
          ref.invalidate(friendRequestsProvider);
          ref.invalidate(friendsProvider);
          ref.invalidate(conversationsProvider);
        }
      }
    },
  );
  ref.onDispose(service.stop);
  return service;
});
