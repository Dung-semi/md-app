import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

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
      onResume: () => ref.invalidate(conversationsProvider),
    );
  }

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
