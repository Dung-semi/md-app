import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/config/env.dart';
import 'core/router/app_router.dart';
import 'core/strings.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/ocean_background.dart';
import 'core/widget/widget_background.dart';
import 'core/widget/widget_bridge.dart';
import 'data/local_store.dart';
import 'features/auth/welcome_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!Env.isConfigured) {
    runApp(const _MissingConfigApp());
    return;
  }

  // Push notifications. If Firebase fails (no Play services), the app
  // still works, just without push.
  try {
    await Firebase.initializeApp();
  } catch (_) {}

  // Session is persisted on the device, so the user stays logged in.
  await Supabase.initialize(
    url: Env.supabaseUrl,
    publishableKey: Env.supabasePublishableKey,
  );

  // Home-screen widget refresh every ~30 min (SPEC 10).
  // Background refresh hands off to this isolate while the app is alive,
  // so only one Supabase client ever rotates the refresh token.
  WidgetBridge.registerMain(Supabase.instance.client);
  scheduleWidgetRefresh();

  WelcomeScreen.seen = await LocalStore.welcomeSeen();

  runApp(const ProviderScope(child: MdApp()));
}

class MdApp extends ConsumerWidget {
  const MdApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: S.appName,
      debugShowCheckedModeBanner: false,
      // Always the ocean look, whatever the system setting (SPEC 6, 18).
      theme: AppTheme.ocean(),
      themeMode: ThemeMode.light,
      builder: (context, child) =>
          OceanBackground(child: child ?? const SizedBox.shrink()),
      routerConfig: ref.watch(routerProvider),
    );
  }
}

class _MissingConfigApp extends StatelessWidget {
  const _MissingConfigApp();

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(S.errNotConfigured, textAlign: TextAlign.center),
          ),
        ),
      ),
    );
  }
}
