import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/settings.dart';
import '../../ui/theme/app_theme.dart';

/// Bottom-navigation shell. Handles the Android back button at the root:
/// * on another tab → returns to Home;
/// * on Home → asks for confirmation (if enabled in Settings) and exits.
/// Back presses inside pushed pages are never intercepted, because those
/// routes live above this shell on the root navigator.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  static const destinations = <PopNavItem>[
    PopNavItem('Home', Icons.home_rounded, key: Key('nav_home')),
    PopNavItem('My Team', Icons.stadium_rounded, key: Key('nav_team')),
    PopNavItem('Transfers', Icons.swap_horiz_rounded, key: Key('nav_transfers')),
    PopNavItem('Leagues', Icons.emoji_events_rounded, key: Key('nav_leagues')),
    PopNavItem('Fixtures', Icons.calendar_month_rounded, key: Key('nav_fixtures')),
    PopNavItem('More', Icons.grid_view_rounded, key: Key('nav_more')),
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
        bottomNavigationBar: PopNavBar(
          items: destinations,
          selectedIndex: shell.currentIndex,
          onSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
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

class PopNavItem {
  const PopNavItem(this.label, this.icon, {this.key});
  final String label;
  final IconData icon;
  final Key? key;
}

/// Bottom bar in the brand band colour. The selected tab sits in a
/// highlight-coloured rounded square with an ink outline.
class PopNavBar extends StatelessWidget {
  const PopNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<PopNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Material(
      color: c.band,
      child: Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: c.ink, width: Gap.stroke))),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 70,
            child: Row(children: [
              for (var i = 0; i < items.length; i++)
                Expanded(child: _tab(context, c, i)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, AppColors c, int i) {
    final item = items[i];
    final selected = i == selectedIndex;
    final fg = selected ? c.onHighlight : c.onBand;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        key: item.key,
        onTap: () => onSelected(i),
        radius: 34,
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            margin: const EdgeInsets.symmetric(horizontal: 1.5, vertical: 7),
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
            decoration: BoxDecoration(
              color: selected ? c.highlight : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: selected ? c.ink : Colors.transparent, width: 2.2),
              boxShadow: selected
                  ? [BoxShadow(color: c.ink, offset: const Offset(2, 2.5), blurRadius: 0)]
                  : null,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(item.icon, size: 22, color: fg),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(item.label.toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: MediaQuery.sizeOf(context).width < 400 ? 8.2 : 9,
                        letterSpacing: 0,
                        color: fg)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
