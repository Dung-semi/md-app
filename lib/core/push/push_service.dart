// ignore_for_file: deprecated_member_use
import 'dart:async';
import 'dart:convert';
import 'dart:ui' show Color;

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../../data/notification_repository.dart';
import 'push_routes.dart';

/// FCM + local notifications (SPEC 11).
///
/// * Background/terminated: the system shows the FCM notification; tapping
///   it opens the app and [onOpen] gets the route.
/// * Foreground: FCM does not show anything, so we show a local
///   notification, except for the chat that is open right now.
class PushService {
  PushService(this._repo, {required this.onOpen, required this.onReceived});

  final NotificationRepository _repo;

  /// Navigate to a route (called on notification tap).
  final void Function(String route) onOpen;

  /// Something arrived (refresh badges/lists).
  final void Function(Map<String, dynamic> data) onReceived;

  static const channelId = 'md_default';
  static const _channelName = 'Thông báo MD';

  final _local = FlutterLocalNotificationsPlugin();
  final _subs = <StreamSubscription<dynamic>>[];
  bool _started = false;
  int _nextId = 0;

  // Registration tokens (getToken/onTokenRefresh/deleteToken) are deprecated in
  // firebase_messaging 17 in favour of FID registration, but they are what
  // FCM HTTP v1 `message.token` is documented to accept, so we keep them.
  FirebaseMessaging get _fcm => FirebaseMessaging.instance;

  AndroidFlutterLocalNotificationsPlugin? get _android => _local
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Call once after sign-in.
  Future<void> start() async {
    if (_started) return;
    _started = true;

    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@drawable/ic_launcher_monochrome',
        ),
      ),
      onDidReceiveNotificationResponse: (r) => _openPayload(r.payload),
    );
    await _android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        _channelName,
        description: 'Tin nhắn, bình luận, lời mời kết bạn',
        importance: Importance.high,
      ),
    );

    _subs.add(FirebaseMessaging.onMessage.listen(_onForeground));
    _subs.add(
      FirebaseMessaging.onMessageOpenedApp.listen((m) => _openData(m.data)),
    );
    _subs.add(_fcm.onTokenRefresh.listen(_register));

    // Opened from a notification while the app was closed.
    final initial = await _fcm.getInitialMessage();
    if (initial != null) _openData(initial.data);
    final launch = await _local.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      _openPayload(launch!.notificationResponse?.payload);
    }

    await registerToken();
  }

  Future<bool> notificationsEnabled() async =>
      await _android?.areNotificationsEnabled() ?? true;

  /// Android 13+ system prompt. Returns true if allowed.
  Future<bool> requestPermission() async {
    final s = await _fcm.requestPermission();
    final ok = s.authorizationStatus == AuthorizationStatus.authorized;
    if (ok) await registerToken();
    return ok;
  }

  Future<void> registerToken() async {
    try {
      final t = await _fcm.getToken();
      if (t != null) await _register(t);
    } catch (_) {
      // No Play services / offline: push just won't work on this device.
    }
  }

  Future<void> _register(String token) async {
    try {
      await _repo.registerToken(token);
    } catch (_) {}
  }

  /// Before signing out: this device should stop getting this user's pushes.
  Future<void> unregister() async {
    try {
      final t = await _fcm.getToken();
      if (t != null) await _repo.removeToken(t);
      await _fcm.deleteToken();
    } catch (_) {}
  }

  Future<void> stop() async {
    for (final s in _subs) {
      await s.cancel();
    }
    _subs.clear();
    _started = false;
  }

  void _onForeground(RemoteMessage m) {
    final data = Map<String, dynamic>.from(m.data);
    onReceived(data);
    if (!shouldShowForeground(data, ActiveChat.userId)) return;
    final n = m.notification;
    if (n == null) return;
    _local.show(
      id: _nextId++,
      title: n.title,
      body: n.body,
      payload: jsonEncode(data),
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          _channelName,
          importance: Importance.high,
          priority: Priority.high,
          color: Color(0xFF2F6BFF),
        ),
      ),
    );
  }

  void _openPayload(String? payload) {
    if (payload == null || payload.isEmpty) return;
    try {
      _openData(Map<String, dynamic>.from(jsonDecode(payload) as Map));
    } catch (_) {}
  }

  void _openData(Map<String, dynamic> data) {
    final route = routeForPush(data);
    if (route != null) onOpen(route);
  }
}
