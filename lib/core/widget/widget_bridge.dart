import 'dart:async';
import 'dart:isolate';
import 'dart:ui' show IsolateNameServer;

import 'package:supabase_flutter/supabase_flutter.dart';

import 'home_widget_service.dart';

/// Lets the workmanager isolate hand the widget refresh to the app's main
/// isolate when the app process is alive.
///
/// Why: each isolate has its own Supabase client. Refresh tokens are
/// single-use, so if the background isolate refreshed the session while the
/// app still held the old token in memory, the app's next refresh would be
/// rejected and the user signed out. With this bridge only one client ever
/// refreshes: the app's (if alive), or the background one (if the app is not
/// running, in which case the app reads the new token from disk on start).
class WidgetBridge {
  const WidgetBridge._();

  static const _portName = 'md_widget_bridge';
  static ReceivePort? _port;

  /// Called once in the app's main isolate after Supabase is ready.
  static void registerMain(SupabaseClient client) {
    _port?.close();
    final port = ReceivePort();
    _port = port;
    IsolateNameServer.removePortNameMapping(_portName);
    IsolateNameServer.registerPortWithName(port.sendPort, _portName);
    port.listen((msg) {
      if (msg is SendPort) {
        msg.send(true); // ack first; the refresh may take a while
        unawaited(HomeWidgetService.refresh(client));
      }
    });
  }

  /// Called in the background isolate. True if the app's main isolate took
  /// the job (then the background isolate must not touch the session).
  static Future<bool> handOffToMain() async {
    final main = IsolateNameServer.lookupPortByName(_portName);
    if (main == null) return false;
    final reply = ReceivePort();
    try {
      main.send(reply.sendPort);
      // A dead isolate never answers.
      await reply.first.timeout(const Duration(seconds: 5));
      return true;
    } on TimeoutException {
      IsolateNameServer.removePortNameMapping(_portName);
      return false;
    } finally {
      reply.close();
    }
  }
}
