import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/push/push_provider.dart';
import '../../core/strings.dart';
import '../../data/providers.dart';

/// Bottom navigation with the 4 tabs from SPEC section 6.
/// Also keeps the Realtime inbox open while signed in, so the unread badge
/// on "Tin nhắn" updates without refreshing.
class MainShell extends ConsumerStatefulWidget {
  const MainShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () {
        ref.invalidate(conversationsProvider);
        ref.invalidate(notificationsProvider);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _startPush());
  }

  /// SPEC 11: register for push after sign-in; ask for the Android 13+
  /// permission once, with an explanation, not at app start.
  Future<void> _startPush() async {
    final push = ref.read(pushServiceProvider);
    try {
      await push.start();
    } catch (_) {
      return; // Firebase unavailable on this device
    }
    if (!mounted || await push.notificationsEnabled()) return;
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_askedKey) ?? false) return;
    await prefs.setBool(_askedKey, true);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.notifications_active_outlined),
        title: const Text(S.pushAskTitle),
        content: const Text(S.pushAskBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(S.notNow),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(S.allow),
          ),
        ],
      ),
    );
    if (ok == true) await push.requestPermission();
  }

  static const _askedKey = 'push_permission_asked_v1';

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(incomingMessagesProvider, (_, next) {
      if (next.hasValue) ref.invalidate(conversationsProvider);
    });
    final unread = ref.watch(unreadTotalProvider);
    final shell = widget.shell;
    final scheme = Theme.of(context).colorScheme;

    Widget chatIcon(IconData icon) => Badge(
      isLabelVisible: unread > 0,
      label: Text(unread > 99 ? '99+' : '$unread'),
      backgroundColor: scheme.secondary,
      textColor: scheme.onSecondary,
      child: Icon(icon),
    );

    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) =>
            shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: S.tabHome,
          ),
          const NavigationDestination(
            icon: Icon(Icons.map_outlined),
            selectedIcon: Icon(Icons.map),
            label: S.tabMap,
          ),
          NavigationDestination(
            icon: chatIcon(Icons.chat_bubble_outline),
            selectedIcon: chatIcon(Icons.chat_bubble),
            label: S.tabChat,
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: S.tabMe,
          ),
        ],
      ),
    );
  }
}
