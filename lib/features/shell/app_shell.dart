import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/settings.dart';

/// Bottom-navigation shell. Handles the Android back button at the root:
/// * on another tab → returns to Home;
/// * on Home → asks for confirmation (if enabled in Settings) and exits.
/// Back presses inside pushed pages are never intercepted, because those
/// routes live above this shell on the root navigator.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const _destinations = [
    NavigationDestination(
        icon: Icon(Icons.space_dashboard_outlined),
        selectedIcon: Icon(Icons.space_dashboard_rounded),
        label: 'Home'),
    NavigationDestination(
        icon: Icon(Icons.stadium_outlined),
        selectedIcon: Icon(Icons.stadium_rounded),
        label: 'My Team'),
    NavigationDestination(
        key: Key('nav_transfers'),
        icon: Icon(Icons.swap_horiz_rounded),
        selectedIcon: Icon(Icons.swap_horizontal_circle_rounded),
        label: 'Transfers'),
    NavigationDestination(
        icon: Icon(Icons.groups_outlined),
        selectedIcon: Icon(Icons.groups_rounded),
        label: 'Players'),
    NavigationDestination(
        icon: Icon(Icons.calendar_month_outlined),
        selectedIcon: Icon(Icons.calendar_month_rounded),
        label: 'Fixtures'),
    NavigationDestination(
        icon: Icon(Icons.grid_view_outlined),
        selectedIcon: Icon(Icons.grid_view_rounded),
        label: 'More'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final confirm = ref.watch(settingsProvider.select((s) => s.exitConfirmation));
    final onHome = shell.currentIndex == 0;
    return PopScope(
      // Allow the system to handle back (exit) only on Home with the
      // confirmation turned off.
      canPop: onHome && !confirm,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (!onHome) {
          shell.goBranch(0);
          return;
        }
        final exit = await showExitDialog(context);
        if (exit == true) await SystemNavigator.pop();
      },
      child: Scaffold(
        body: shell,
        bottomNavigationBar: NavigationBar(
          selectedIndex: shell.currentIndex,
          destinations: _destinations,
          // Six destinations: on narrow phones only the selected label is
          // shown so every icon keeps a comfortable touch target.
          labelBehavior: MediaQuery.sizeOf(context).width < 380
              ? NavigationDestinationLabelBehavior.onlyShowSelected
              : NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: (i) =>
              shell.goBranch(i, initialLocation: i == shell.currentIndex),
        ),
      ),
    );
  }
}

/// Arabic exit confirmation, as specified. Rendered right-to-left.
Future<bool?> showExitDialog(BuildContext context) {
  return showDialog<bool>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        icon: const Icon(Icons.logout_rounded),
        title: const Text('هل تريد الخروج من التطبيق؟', textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.spaceBetween,
        actions: [
          TextButton(
            key: const Key('exit_cancel'),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            key: const Key('exit_confirm'),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('خروج'),
          ),
        ],
      ),
    ),
  );
}
