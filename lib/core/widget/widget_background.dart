import 'dart:ui' show DartPluginRegistrant;

import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:workmanager/workmanager.dart';

import '../config/env.dart';
import 'home_widget_service.dart';
import 'widget_bridge.dart';

const _taskName = 'md_widget_refresh';

/// Entry point of the background isolate started by workmanager.
@pragma('vm:entry-point')
void widgetCallbackDispatcher() {
  Workmanager().executeTask((task, _) async {
    DartPluginRegistrant.ensureInitialized();
    if (!Env.isConfigured) return true;
    // App running: let its own Supabase client do it (see WidgetBridge).
    if (await WidgetBridge.handOffToMain()) return true;
    try {
      // Same on-device session storage as the app (SPEC 10).
      await Supabase.initialize(
        url: Env.supabaseUrl,
        publishableKey: Env.supabasePublishableKey,
      );
    } catch (_) {
      // Already initialized in this isolate.
    }
    await HomeWidgetService.refresh(Supabase.instance.client);
    // Always "success": a failed refresh just waits for the next period.
    return true;
  });
}

/// Starts the ~30 minute refresh (only with network). Safe to call on every
/// app start: an existing schedule is kept.
Future<void> scheduleWidgetRefresh() async {
  try {
    await Workmanager().initialize(widgetCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _taskName,
      _taskName,
      frequency: const Duration(minutes: 30),
      constraints: Constraints(networkType: NetworkType.connected),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  } catch (_) {}
}
