import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/account/accounts_screen.dart';
import 'features/account/connect_screen.dart';
import 'features/account/login_webview_screen.dart';
import 'features/chips/chips_screen.dart';
import 'features/compare/compare_screen.dart';
import 'features/fixtures/fixtures_screen.dart';
import 'features/fixtures/match_screen.dart';
import 'features/gameweek/gameweek_summary_screen.dart';
import 'features/history/history_screen.dart';
import 'features/insights/insights_screens.dart';
import 'features/insights/price_changes_screen.dart';
import 'features/home/home_screen.dart';
import 'features/leagues/cups.dart';
import 'features/leagues/league_screen.dart';
import 'features/leagues/managers_compare_screen.dart';
import 'features/leagues/leagues_screen.dart';
import 'features/leagues/manager_screen.dart';
import 'features/live/live_screen.dart';
import 'features/more/more_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/players/player_detail_screen.dart';
import 'features/players/players_screen.dart';
import 'features/settings/legal_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/app_shell.dart';
import 'features/stats/stats_screen.dart';
import 'features/table/league_table_screen.dart';
import 'features/team/my_team_screen.dart';
import 'features/transfers/transfers_screen.dart';
import 'state/settings.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

class _OnboardingListenable extends ChangeNotifier {
  void ping() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _OnboardingListenable();
  ref.listen(settingsProvider.select((s) => s.onboardingDone), (_, _) => refresh.ping());
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/home',
    refreshListenable: refresh,
    redirect: (context, state) {
      final done = ref.read(settingsProvider).onboardingDone;
      final atOnboarding = state.matchedLocation == '/onboarding';
      if (!done && !atOnboarding) return '/onboarding';
      if (done && atOnboarding) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (c, s) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: '/home', builder: (c, s) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/team', builder: (c, s) => const MyTeamScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/transfers', builder: (c, s) => const TransfersScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/leagues', builder: (c, s) => const LeaguesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/fixtures', builder: (c, s) => const FixturesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: '/more', builder: (c, s) => const MoreScreen()),
          ]),
        ],
      ),
      // Full-screen routes pushed above the shell.
      GoRoute(
        path: '/player/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) =>
            PlayerDetailScreen(playerId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: '/compare',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => CompareScreen(
          initialIds: (s.uri.queryParameters['ids'] ?? '')
              .split(',')
              .map(int.tryParse)
              .whereType<int>()
              .toList(),
        ),
      ),
      GoRoute(
          path: '/table',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const LeagueTableScreen()),
      GoRoute(
          path: '/players',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const PlayersScreen()),
      GoRoute(
        path: '/league/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => LeagueScreen(
          leagueId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
          h2h: s.uri.queryParameters['type'] == 'h2h',
        ),
      ),
      GoRoute(
          path: '/prices',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const PriceChangesScreen()),
      GoRoute(
          path: '/injuries',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const InjuriesScreen()),
      GoRoute(
        path: '/injuries/:team',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => TeamInjuriesScreen(teamId: int.tryParse(s.pathParameters['team'] ?? '') ?? 0),
      ),
      GoRoute(
          path: '/new-players',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const NewPlayersScreen()),
      GoRoute(
          path: '/most-valuable',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const MostValuableScreen()),
      GoRoute(
          path: '/best-leagues',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const BestLeaguesScreen()),
      GoRoute(
          path: '/set-pieces',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const SetPiecesScreen()),
      GoRoute(
        path: '/gameweek',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => GameweekSummaryScreen(initialGw: int.tryParse(s.uri.queryParameters['gw'] ?? '')),
      ),
      GoRoute(
        path: '/match/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => MatchScreen(fixtureId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
        path: '/cup/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => CupScreen(
          cupId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0,
          name: s.uri.queryParameters['name'] ?? 'Cup',
        ),
      ),
      GoRoute(
        path: '/managers/compare',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => ManagersCompareScreen(
          ids: (s.uri.queryParameters['ids'] ?? '').split(',').map(int.tryParse).whereType<int>().toList(),
          gw: int.tryParse(s.uri.queryParameters['gw'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/manager/:id',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) =>
            ManagerScreen(entryId: int.tryParse(s.pathParameters['id'] ?? '') ?? 0),
      ),
      GoRoute(
          path: '/live',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const LiveScreen()),
      GoRoute(
          path: '/stats',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const StatsScreen()),
      GoRoute(
          path: '/history',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const HistoryScreen()),
      GoRoute(
          path: '/chips',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const ChipsScreen()),
      GoRoute(
          path: '/settings',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const SettingsScreen()),
      GoRoute(
          path: '/connect',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const ConnectScreen()),
      GoRoute(
          path: '/accounts',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const AccountsScreen()),
      GoRoute(
          path: '/login',
          parentNavigatorKey: rootNavigatorKey,
          builder: (c, s) => const LoginWebViewScreen()),
      GoRoute(
        path: '/legal/:doc',
        parentNavigatorKey: rootNavigatorKey,
        builder: (c, s) => LegalScreen(doc: s.pathParameters['doc'] ?? 'about'),
      ),
    ],
  );
});
