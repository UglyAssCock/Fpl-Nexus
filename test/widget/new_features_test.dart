import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus_xi/domain/fixture_difficulty.dart';
import 'package:nexus_xi/features/shell/app_shell.dart';

import '../helpers/fake_http.dart';
import '../helpers/fixtures.dart';
import '../helpers/test_app.dart';

void main() {
  group('Premier League table', () {
    test('home + away records add up to the overall table', () {
      final b = loadBootstrap();
      final f = loadFixtures();
      final all = {for (final r in computeTeamTable(b, f)) r.team.id: r};
      final home = {for (final r in computeTeamTable(b, f, venue: TableVenue.home)) r.team.id: r};
      final away = {for (final r in computeTeamTable(b, f, venue: TableVenue.away)) r.team.id: r};
      for (final id in all.keys) {
        expect(home[id]!.played + away[id]!.played, all[id]!.played);
        expect(home[id]!.points + away[id]!.points, all[id]!.points);
        expect(home[id]!.gf + away[id]!.gf, all[id]!.gf);
        expect(all[id]!.matches, hasLength(all[id]!.played));
      }
      final table = computeTeamTable(b, f);
      for (var i = 1; i < table.length; i++) {
        expect(table[i - 1].points >= table[i].points, isTrue);
      }
      expect(table.first.played, greaterThan(0));
    });

    testWidgets('opens from Fixtures, switches venue and expands a club', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Fixtures')));
      await settle(tester);
      await tester.tap(find.byKey(const Key('tab_table')));
      await settle(tester);
      expect(find.byKey(const Key('league_table')), findsOneWidget);

      final b = loadBootstrap();
      final leader = computeTeamTable(b, loadFixtures()).first.team;
      final row = find.byKey(Key('table_row_${leader.shortName}'));
      expect(row, findsOneWidget);
      await tester.tap(row);
      await settle(tester);
      expect(find.byKey(Key('table_panel_${leader.shortName}')), findsOneWidget);
      expect(find.text('Latest results'), findsOneWidget);

      await tester.tap(find.text('Home').last);
      await settle(tester);
      expect(find.byKey(Key('table_panel_${leader.shortName}')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('narrow screens render the table without overflow', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester, size: const Size(320, 640));
      final ctx = tester.element(find.byType(AppShell));
      GoRouter.of(ctx).push('/table');
      await settle(tester);
      expect(find.byKey(const Key('league_table')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('Transfers is a bottom-navigation tab', (tester) async {
    final env = TestEnv();
    await env.pumpApp(tester);
    await tester.tap(find.byKey(const Key('nav_transfers')));
    await settle(tester);
    expect(find.text('No team connected'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('player profile: metric chips, bar breakdown and stat ranking', (tester) async {
    final env = TestEnv();
    env.http.handler = (o) => o.path.contains('/element-summary/')
        ? FakeResponse(200, fixtureText('element_summary.json'))
        : FakeResponse(404, '"Not found."');
    await env.pumpApp(tester);
    final ctx = tester.element(find.byType(AppShell));
    GoRouter.of(ctx).push('/player/496');
    await settle(tester, 12);

    final explorer = find.byKey(const Key('performance_explorer'));
    await tester.scrollUntilVisible(explorer, 300);
    expect(explorer, findsOneWidget);

    final summary = jsonDecode(fixtureText('element_summary.json')) as Map<String, dynamic>;
    final last = (summary['history'] as List).last as Map<String, dynamic>;
    // The latest gameweek is selected by default.
    expect(find.descendant(of: explorer, matching: find.text('GW${last['round']}')), findsOneWidget);

    await Scrollable.ensureVisible(tester.element(explorer), alignment: 0.1);
    await settle(tester, 3);
    await tester.tap(find.byKey(const Key('metric_min')));
    await settle(tester);
    expect(find.byKey(const ValueKey('chart_min_last10')), findsOneWidget);
    await tester.tap(find.text('Season'));
    await settle(tester);
    expect(find.byKey(const ValueKey('chart_min_season')), findsOneWidget);

    await tester.drag(find.byType(Scrollable).first, const Offset(0, 3000));
    await settle(tester);
    await tester.tap(find.byKey(const Key('stat_Total points')));
    await settle(tester);
    expect(find.byKey(const Key('ranking_sheet')), findsOneWidget);
    expect(find.textContaining('ranks #'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('accounts: switcher and manager list', (tester) async {
    final env = TestEnv(settings: {
      'accounts_v1': jsonEncode([
        {'id': 111, 'team': 'Alpha FC', 'manager': 'Ann Alpha'},
        {'id': 222, 'team': 'Beta United', 'manager': 'Ben Beta'},
      ]),
      'manager_id': 111,
    });
    await env.pumpApp(tester);
    await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('more_account')));
    await settle(tester);
    expect(find.byKey(const Key('account_switcher')), findsOneWidget);
    expect(find.text('Beta United'), findsOneWidget);
    await tester.tap(find.byKey(const Key('account_222')));
    await settle(tester);
    expect(find.text('Switched to Beta United'), findsOneWidget);
    expect(env.store.get<int>('manager_id'), 222);

    await tester.tap(find.byKey(const Key('more_accounts')));
    await settle(tester);
    expect(find.byKey(const Key('accounts_list')), findsOneWidget);
    expect(find.text('2/30'), findsOneWidget);

    await tester.tap(find.byKey(const Key('account_menu_111')));
    await settle(tester);
    await tester.tap(find.text('Remove'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('confirm_remove')));
    await settle(tester);
    expect(find.text('Alpha FC'), findsNothing);
    expect(find.text('1/30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
