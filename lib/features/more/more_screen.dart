import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
import '../account/accounts_screen.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/common.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final entry = ref.watch(myEntryProvider).value?.data;
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;

    Widget tile(String key, IconData icon, String title, String subtitle, String route,
            {Color? tint}) =>
        AppCard(
          key: Key('more_$key'),
          padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: Gap.m),
          onTap: () => const {'/transfers', '/leagues'}.contains(route)
              ? context.go(route)
              : context.push(route),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: (tint ?? scheme.primary).withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(Gap.radiusS),
              ),
              child: Icon(icon, color: tint ?? scheme.primary),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle, style: TextStyle(color: c.muted, fontSize: 12.5)),
              ]),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ]),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('More')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
        children: [
          AppCard(
            key: const Key('more_account'),
            onTap: () => session.accounts.isEmpty
                ? context.push('/connect')
                : showAccountSwitcher(context),
            child: Row(children: [
              const BrandMark(size: 44),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    entry?.teamName ?? (session.hasManager ? 'Manager ${session.managerId}' : 'Not connected'),
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    switch (session.mode) {
                      SessionMode.signedIn => 'Signed in · full access',
                      SessionMode.manager => 'Manager ID linked · read-only',
                      SessionMode.none => 'Tap to link your FPL team',
                    }
                    + (session.accounts.length > 1 ? ' · ${session.accounts.length} teams saved' : ''),
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                ]),
              ),
              Icon(session.accounts.isEmpty ? Icons.chevron_right_rounded : Icons.swap_vert_rounded,
                  color: c.muted),
            ]),
          ),
          const SectionHeader('Manage'),
          tile('accounts', Icons.manage_accounts_rounded, 'Accounts',
              'Save up to $kMaxAccounts teams and switch in one tap', '/accounts'),
          const SizedBox(height: Gap.s),
          tile('chips', Icons.bolt_rounded, 'Chips', 'Availability and activation', '/chips'),
          const SizedBox(height: Gap.s),
          tile('players', Icons.groups_rounded, 'Player database', 'Search, filter and compare every player',
              '/players'),
          const SectionHeader('Analyse'),
          tile('table', Icons.format_list_numbered_rounded, 'Premier League table',
              'Standings, form, home and away', '/table'),
          const SizedBox(height: Gap.s),
          tile('live', Icons.sensors_rounded, 'Live Gameweek', 'Provisional points as matches play', '/live',
              tint: c.danger),
          const SizedBox(height: Gap.s),
          tile('stats', Icons.insights_rounded, 'Statistics', 'Leaders, value, transfers and teams', '/stats'),
          const SizedBox(height: Gap.s),
          tile('history', Icons.timeline_rounded, 'History', 'Seasons, ranks and past transfers', '/history'),
          const SizedBox(height: Gap.s),
          tile('gameweek', Icons.event_note_rounded, 'Gameweek summary',
              'Scores, chips, Team of the Week and Season', '/gameweek'),
          const SectionHeader('Market & news'),
          tile('prices', Icons.trending_up_rounded, 'Price changes',
              'Rise / fall outlook, recent changes, your selling prices', '/prices',
              tint: c.success),
          const SizedBox(height: Gap.s),
          tile('injuries', Icons.healing_rounded, 'Injury news', 'Latest news and injured players by club',
              '/injuries', tint: c.danger),
          const SizedBox(height: Gap.s),
          tile('new_players', Icons.fiber_new_rounded, 'Newly added players', 'The latest players added to FPL',
              '/new-players'),
          const SizedBox(height: Gap.s),
          tile('set_pieces', Icons.sports_rounded, 'Set-piece takers', 'Penalties, free kicks and corners',
              '/set-pieces'),
          const SectionHeader('Top 100'),
          tile('most_valuable', Icons.diamond_rounded, 'Most valuable teams', 'Highest team value + bank',
              '/most-valuable'),
          const SizedBox(height: Gap.s),
          tile('best_leagues', Icons.workspace_premium_rounded, 'Best leagues',
              'Private leagues with the highest average score', '/best-leagues'),
          const SectionHeader('App'),
          tile('settings', Icons.settings_rounded, 'Settings', 'Theme, notifications, data and account', '/settings',
              tint: c.muted),
          const SizedBox(height: Gap.xl),
          Text(AppConfig.disclaimer,
              textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: c.muted)),
        ],
      ),
    );
  }
}
