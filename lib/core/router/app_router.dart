import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../features/friends/friends_screen.dart';
import '../../features/friends/user_profile_screen.dart';
import '../../features/auth/login_screen.dart';
import '../../features/camera/camera_screen.dart';
import '../../features/auth/signup_screen.dart';
import '../../features/auth/welcome_screen.dart';
import '../../features/chat/chat_room_screen.dart';
import '../../features/chat/chat_screen.dart';
import '../../features/home/home_screen.dart';
import '../../features/map/map_screen.dart';
import '../../features/map/place_screen.dart';
import '../../features/notifications/notifications_screen.dart';
import '../../features/post/post_detail_screen.dart';
import '../../features/profile/profile_screen.dart';
import '../../features/shell/main_shell.dart';

class Routes {
  const Routes._();
  static const login = '/login';
  static const signup = '/signup';
  static const welcome = '/welcome';
  static const home = '/home';
  static const map = '/map';
  static const chat = '/chat';
  static const me = '/me';
  static const camera = '/camera';
  static const post = '/post/:id';
  static String postPath(String id) => '/post/$id';
  static const place = '/place';
  static String placePath(double lat, double lng) =>
      '/place?lat=${lat.toStringAsFixed(6)}&lng=${lng.toStringAsFixed(6)}';
  static const friends = '/friends';
  static const user = '/user/:id';
  static String userPath(String id) => '/user/$id';
  static const notifications = '/notifications';
  static const chatRoom = '/chat/:id';
  static String chatPath(String userId) => '/chat/$userId';
}

/// Notifies go_router to re-run redirects when auth state changes.
class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<dynamic> stream) {
    _sub = stream.listen((_) => notifyListeners());
  }
  late final StreamSubscription<dynamic> _sub;
  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final refresh = _AuthRefresh(auth.authStateChanges);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    initialLocation: Routes.home,
    refreshListenable: refresh,
    redirect: (context, state) {
      final loggedIn = auth.currentSession != null;
      final loc = state.matchedLocation;
      final onAuthPage =
          loc == Routes.login || loc == Routes.signup || loc == Routes.welcome;
      if (!loggedIn && !WelcomeScreen.seen && loc != Routes.welcome) {
        return Routes.welcome;
      }
      if (!loggedIn && !onAuthPage) return Routes.login;
      if (loggedIn && onAuthPage) return Routes.home;
      return null;
    },
    routes: [
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.signup, builder: (_, _) => const SignupScreen()),
      GoRoute(path: Routes.welcome, builder: (_, _) => const WelcomeScreen()),
      // Full-screen routes above the tab bar.
      GoRoute(path: Routes.camera, builder: (_, _) => const CameraScreen()),
      GoRoute(path: Routes.friends, builder: (_, _) => const FriendsScreen()),
      GoRoute(
        path: Routes.notifications,
        builder: (_, _) => const NotificationsScreen(),
      ),
      GoRoute(
        path: Routes.user,
        builder: (_, state) =>
            UserProfileScreen(userId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.chatRoom,
        builder: (_, state) =>
            ChatRoomScreen(userId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.post,
        builder: (_, state) =>
            PostDetailScreen(postId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: Routes.place,
        builder: (_, state) => PlaceScreen(
          lat: double.tryParse(state.uri.queryParameters['lat'] ?? '') ?? 0,
          lng: double.tryParse(state.uri.queryParameters['lng'] ?? '') ?? 0,
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.map, builder: (_, _) => const MapScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: Routes.chat, builder: (_, _) => const ChatScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: Routes.me,
                builder: (_, _) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});
