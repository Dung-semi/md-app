import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app_config_repository.dart';
import 'auth_repository.dart';
import 'friend_repository.dart';
import 'geocoder.dart';
import 'message_repository.dart';
import 'notification_repository.dart';
import 'post_repository.dart';
import 'profile_repository.dart';

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(ref.watch(supabaseClientProvider)),
);

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(supabaseClientProvider)),
);

final postRepositoryProvider = Provider<PostRepository>(
  (ref) => PostRepository(ref.watch(supabaseClientProvider)),
);

/// Emits whenever the user signs in or out.
final authStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(authRepositoryProvider).authStateChanges,
);

/// The signed-in user's profile (reloads when auth state changes).
final myProfileProvider = FutureProvider<Profile?>((ref) async {
  ref.watch(authStateProvider);
  return ref.watch(profileRepositoryProvider).getMyProfile();
});

/// Server-side settings (loaded once, defaults if offline).
final appConfigProvider = FutureProvider<AppConfig>(
  (ref) => AppConfigRepository(ref.watch(supabaseClientProvider)).load(),
);

final geocoderProvider = FutureProvider<Geocoder>((ref) async {
  final cfg = await ref.watch(appConfigProvider.future);
  return Geocoder(baseUrl: cfg.geocoderBaseUrl);
});

/// "Ảnh của tôi" (first page). Invalidate after posting or deleting.
final myPostsProvider = FutureProvider<List<MyPost>>((ref) async {
  ref.watch(authStateProvider);
  return ref.watch(postRepositoryProvider).myPosts();
});

final postDetailProvider = FutureProvider.autoDispose
    .family<PostDetail?, String>(
      (ref, id) => ref.watch(postRepositoryProvider).getPost(id),
    );

final friendRepositoryProvider = Provider<FriendRepository>(
  (ref) => FriendRepository(ref.watch(supabaseClientProvider)),
);

final friendsProvider = FutureProvider<List<UserSummary>>((ref) async {
  ref.watch(authStateProvider);
  return ref.watch(friendRepositoryProvider).friends();
});

final friendRequestsProvider = FutureProvider<List<FriendRequest>>((ref) async {
  ref.watch(authStateProvider);
  return ref.watch(friendRepositoryProvider).requests();
});

/// Number of requests waiting for my answer (badge on "Bạn bè").
final incomingRequestCountProvider = Provider<int>(
  (ref) =>
      ref
          .watch(friendRequestsProvider)
          .value
          ?.where((r) => r.incoming)
          .length ??
      0,
);

final messageRepositoryProvider = Provider<MessageRepository>(
  (ref) => MessageRepository(ref.watch(supabaseClientProvider)),
);

/// Tab "Tin nhắn". Invalidated on new messages, after sending/reading.
final conversationsProvider = FutureProvider<List<Conversation>>((ref) async {
  ref.watch(authStateProvider.select((s) => s.value?.session?.user.id));
  return ref.watch(messageRepositoryProvider).conversations();
});

/// Badge on the "Tin nhắn" tab.
final unreadTotalProvider = Provider<int>(
  (ref) =>
      ref
          .watch(conversationsProvider)
          .value
          ?.fold<int>(0, (s, c) => s + c.unreadCount) ??
      0,
);

/// Messages sent to me, live (Realtime on `messages` only, SPEC 8.4).
/// One channel per signed-in user; closed on sign-out.
final incomingMessagesProvider = StreamProvider<IncomingMessage>((ref) {
  final uid = ref.watch(
    authStateProvider.select((s) => s.value?.session?.user.id),
  );
  final repo = ref.watch(messageRepositoryProvider);
  if (uid == null || repo.myId == null) return const Stream.empty();
  final ctrl = StreamController<IncomingMessage>();
  final ch = repo.subscribeIncoming(ctrl.add);
  ref.onDispose(() {
    repo.unsubscribe(ch);
    ctrl.close();
  });
  return ctrl.stream;
});

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => NotificationRepository(ref.watch(supabaseClientProvider)),
);

/// 🔔 list (SPEC 6.10). Invalidated on push, resume and after reading.
final notificationsProvider = FutureProvider<List<AppNotification>>((
  ref,
) async {
  ref.watch(authStateProvider.select((s) => s.value?.session?.user.id));
  return ref.watch(notificationRepositoryProvider).list();
});

final unreadNotificationCountProvider = Provider<int>(
  (ref) =>
      ref.watch(notificationsProvider).value?.where((n) => n.unread).length ??
      0,
);
