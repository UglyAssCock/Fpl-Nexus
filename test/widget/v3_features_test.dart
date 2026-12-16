import 'dart:convert';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus_xi/features/shell/app_shell.dart';

import '../helpers/fake_http.dart';
import '../helpers/fixtures.dart';
import '../helpers/test_app.dart';

FakeResponse serve(RequestOptions o) {
  final p = o.path;
  if (RegExp(r'/entry/\d+/$').hasMatch(p)) return FakeResponse(200, fixtureText('entry.json'));
  if (p.endsWith('/history/')) return FakeResponse(200, fixtureText('entry_history.json'));
  if (p.contains('/picks/')) return FakeResponse(200, fixtureText('picks_gw15.json'));
  if (p.contains('/event/') && p.endsWith('/live/')) return FakeResponse(200, fixtureText('live_gw15.json'));
  if (p.contains('/leagues-classic/')) return FakeResponse(200, fixtureText('classic_standings.json'));
  if (p == '/dream-team/') return FakeResponse(200, fixtureText('dream_team_season.json'));
  if (p.startsWith('/dream-team/')) return FakeResponse(200, fixtureText('dream_team_gw15.json'));
  if (p.contains('most-valuable')) return FakeResponse(200, fixtureText('most_valuable.json'));
  if (p.contains('best-classic')) return FakeResponse(200, fixtureText('best_leagues.json'));
  if (p.contains('/leagues-h2h-matches/')) {
    return FakeResponse(200, jsonEncode({
      'has_next': false,
      'page': 1,
      'results': [
        {
          'id': 1, 'event': 16, 'league': 2521286, 'is_knockout': true, 'knockout_name': 'Round of 64',
          'entry_1_entry': 1234567, 'entry_1_name': 'Test XI', 'entry_1_player_name': 'Test Manager', 'entry_1_points': 61,
          'entry_2_entry': 999, 'entry_2_name': 'Rival FC', 'entry_2_player_name': 'Riv Al', 'entry_2_points': 55,
          'is_bye': false, 'winner': 1234567,
        }
      ],
    }));
  }
  return FakeResponse(404, '"Not found."');
}

Future<TestEnv> linked(WidgetTester tester,
    {Map<String, Object> settings = const {}, Size size = const Size(412, 915)}) async {
  final env = TestEnv(settings: {'manager_id': 1234567, ...settings});
  env.http.handler = serve;
  await tester.runAsync(() => env.pumpApp(tester, size: size));
  await pumpData(tester);
  return env;
}

Future<void> pumpData(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await settle(tester);
  }
}

Future<void> go(WidgetTester tester, String route) async {
  GoRouter.of(tester.element(find.byType(AppShell, skipOffstage: false))).push(route);
  await pumpData(tester);
}

void main() {
  group('Leagues & cups', () {
    testWidgets('favourites pin a league; Cups tab lists FPL and league cups', (tester) async {
      final env = await linked(tester);
      await tester.tap(find.byKey(const Key('nav_leagues')));
      await pumpData(tester);
      expect(find.byKey(const Key('tab_cups')), findsOneWidget);

      await tester.tap(find.byKey(const Key('fav_classic:7735')).first);
      await settle(tester);
      expect(find.text('FAVOURITES'), findsOneWidget);
      expect(find.byKey(const Key('fav_7735')), findsOneWidget);
      expect(env.store.get<String>('favourites_v1'), contains('7735'));

      await tester.tap(find.byKey(const Key('tab_cups')));
      await pumpData(tester);
      expect(find.byKey(const Key('cups_list')), findsOneWidget);
      expect(find.text('FPL CUP'), findsWidgets);
      // The overall league's cup is the FPL Cup: listed once, not twice.
      expect(find.byKey(const Key('cup_2521286')), findsNothing);
      await tester.tap(find.text('All FPL Cup rounds'));
      await pumpData(tester);
      expect(find.text('Rival FC'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cup_compare_1')));
      await pumpData(tester);
      expect(find.text('Head to head'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('league: months, new entries, movement, race and compare', (tester) async {
      await linked(tester);
      await go(tester, '/league/314');
      expect(find.byKey(const Key('league_phases')), findsOneWidget);

      await tester.tap(find.byKey(const Key('league_tab_movement')));
      await pumpData(tester);
      expect(find.byKey(const Key('move_from')), findsOneWidget);

      await tester.tap(find.byKey(const Key('league_tab_race')));
      await pumpData(tester);
      expect(find.byKey(const Key('league_race')), findsOneWidget);
      await tester.tap(find.byKey(const Key('race_play')));
      await settle(tester, 20);

      await tester.tap(find.byKey(const Key('league_tab_standings')));
      await pumpData(tester);
      await tester.tap(find.byKey(const Key('league_compare_mode')));
      await settle(tester);
      final rows = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('standing_'));
      await tester.tap(rows.at(0));
      await settle(tester);
      await tester.tap(rows.at(1));
      await settle(tester);
      expect(find.byKey(const Key('league_compare_go')), findsOneWidget);
      // A third manager needs the rewarded unlock: the offer sheet appears.
      await tester.tap(rows.at(2));
      await settle(tester);
      expect(find.text('Compare more league rivals'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('fixture opens the match centre with facts, line-ups and stats', (tester) async {
    await linked(tester);
    await go(tester, '/match/145');
    expect(find.byKey(const Key('match_score')), findsOneWidget);
    expect(find.byKey(const Key('match_facts')), findsOneWidget);
    await tester.tap(find.byKey(const Key('match_tab_lineups')));
    await pumpData(tester);
    expect(find.textContaining('STARTING XI'), findsWidgets);
    await tester.tap(find.byKey(const Key('match_tab_stats')));
    await pumpData(tester);
    expect(find.text('Match statistics'.toUpperCase()), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Form guide · last 5'.toUpperCase()), 300,
        scrollable: find.byType(Scrollable).last);
    await tester.scrollUntilVisible(find.byKey(const Key('match_season')), 300,
        scrollable: find.byType(Scrollable).last);
    expect(tester.takeException(), isNull);
  });

  testWidgets('gameweek summary: chips, team of the week and of the season', (tester) async {
    await linked(tester);
    await go(tester, '/gameweek?gw=15');
    expect(find.byKey(const Key('gw_chips')), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('totw_pitch')), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const Key('player_of_week')), findsOneWidget);
    await tester.tap(find.byKey(const Key('gw_chip_season')));
    await pumpData(tester);
    expect(find.byKey(const Key('tots_pitch')), findsOneWidget);
    expect(find.byKey(const Key('player_of_season')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('price changes: predictions, filters, recent and my squad', (tester) async {
    await linked(tester);
    await go(tester, '/prices');
    expect(find.byKey(const Key('price_predictions')), findsOneWidget);
    await tester.tap(find.byKey(const Key('scope_pos_4')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('price_tab_recent')));
    await pumpData(tester);
    expect(find.byKey(const Key('price_recent')), findsOneWidget);
    await tester.tap(find.byKey(const Key('price_tab_mine')));
    await pumpData(tester);
    expect(find.byKey(const Key('price_mine')), findsOneWidget);
    expect(find.textContaining('sign in to see them'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('injury news: latest and by club with details', (tester) async {
    await linked(tester);
    await go(tester, '/injuries');
    expect(find.byKey(const Key('inj_latest')), findsOneWidget);
    await tester.tap(find.byKey(const Key('inj_tab_teams')));
    await pumpData(tester);
    final first = find.byWidgetPredicate((w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('inj_team_')).first;
    await tester.tap(first);
    await pumpData(tester);
    expect(find.text('EXPECTED BACK').evaluate().isNotEmpty || find.text('Full squad available').evaluate().isNotEmpty,
        isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('top 100 lists, new players and set pieces render', (tester) async {
    await linked(tester);
    for (final (route, key) in [
      ('/most-valuable', 'most_valuable'),
      ('/best-leagues', 'best_leagues'),
      ('/new-players', 'new_players'),
      ('/set-pieces', 'set_pieces'),
    ]) {
      await go(tester, route);
      expect(find.byKey(Key(key)), findsOneWidget, reason: route);
      GoRouter.of(tester.element(find.byType(AppShell, skipOffstage: false))).pop();
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('manager screen stats row keeps values apart', (tester) async {
    await linked(tester);
    await go(tester, '/manager/1234567');
    expect(find.byKey(const Key('manager_gw_stats')), findsOneWidget);
    expect(find.byType(VerticalDivider), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('deadline reminders: 24 h and 2 h presets plus a custom time', (tester) async {
    final env = await linked(tester, settings: {'notify_deadline': true});
    await go(tester, '/settings');
    await tester.scrollUntilVisible(find.byKey(const Key('lead_add_custom')), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const Key('lead_1440')), findsOneWidget);
    expect(find.byKey(const Key('lead_120')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('lead_add_custom')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('lead_add_custom')));
    await settle(tester);
    expect(find.byKey(const Key('custom_hours_slider')), findsOneWidget);
    await tester.tap(find.text('12 h'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('custom_hours_save')));
    await settle(tester);
    expect(find.byKey(const Key('lead_custom_720')), findsOneWidget);
    expect(env.store.get<String>('notify_deadline_leads'), '120,720,1440');
  });

  testWidgets('connect offers sign in and account creation in the app', (tester) async {
    await linked(tester);
    await go(tester, '/connect');
    await tester.scrollUntilVisible(find.byKey(const Key('sign_up_pl')), 300,
        scrollable: find.byType(Scrollable).last);
    expect(find.byKey(const Key('sign_in_pl')), findsOneWidget);
    expect(find.text('Create a free FPL account'), findsOneWidget);
  });

  testWidgets('new screens fit a 320 px wide phone', (tester) async {
    await linked(tester, size: const Size(320, 640));
    for (final route in [
      '/league/314', '/match/145', '/gameweek?gw=15', '/prices', '/injuries', '/most-valuable',
      '/best-leagues', '/new-players', '/set-pieces', '/manager/1234567', '/cup/2521286?name=Cup',
      '/managers/compare?ids=1234567,999&gw=15',
    ]) {
      await go(tester, route);
      expect(tester.takeException(), isNull, reason: route);
      GoRouter.of(tester.element(find.byType(AppShell, skipOffstage: false))).pop();
      await settle(tester);
    }
    await tester.tap(find.byKey(const Key('nav_leagues')));
    await pumpData(tester);
    await tester.tap(find.byKey(const Key('tab_cups')));
    await pumpData(tester);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('nav_team')));
    await pumpData(tester);
    await tester.tap(find.byKey(const Key('tab_gw_points')));
    await pumpData(tester);
    await tester.ensureVisible(find.byKey(const Key('slot_411')));
    await settle(tester);
    await tester.tap(find.byKey(const Key('slot_411')));
    await pumpData(tester);
    expect(find.byKey(const Key('player_gw_sheet')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  group('GW points', () {
    testWidgets('My Team has a Points tab; tapping a player shows their GW breakdown', (tester) async {
      await linked(tester);
      await tester.tap(find.byKey(const Key('nav_team')));
      await pumpData(tester);
      expect(find.byKey(const Key('tab_pick_team')), findsOneWidget);
      await tester.tap(find.byKey(const Key('tab_gw_points')));
      await pumpData(tester);

      expect(find.byKey(const Key('gw_points_summary')), findsOneWidget);
      expect(find.byKey(const Key('gw_points_title')), findsOneWidget);
      // Official GW score from the picks endpoint and the bench points.
      expect(find.text('72'), findsWidgets);
      expect(find.text('15'), findsWidgets);
      // Next is disabled on the latest gameweek; previous goes back one.
      expect(tester.widget<IconButton>(find.byKey(const Key('gw_points_next'))).onPressed, isNull);

      // Captain: 6 points doubled.
      await tester.ensureVisible(find.byKey(const Key('slot_411')));
      await settle(tester);
      expect(find.text('12 pts'), findsOneWidget);
      await tester.tap(find.byKey(const Key('slot_411')));
      await pumpData(tester);
      expect(find.byKey(const Key('player_gw_sheet')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('player_gw_points'))).data, '12');
      expect(find.text('Captain ×2'), findsOneWidget);
      expect(find.text('Goals scored'), findsOneWidget);
      expect(find.byKey(const Key('player_gw_profile')), findsOneWidget);

      await tester.tap(find.byKey(const Key('player_gw_profile')));
      await pumpData(tester);
      expect(find.byKey(const Key('player_gw_sheet')), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('another manager: tapping a player opens the GW sheet, not the profile', (tester) async {
      await linked(tester);
      await go(tester, '/manager/1234567');
      await tester.scrollUntilVisible(find.byKey(const Key('slot_166')), 300,
          scrollable: find.byType(Scrollable).last);
      await settle(tester);
      await tester.tap(find.byKey(const Key('slot_166')));
      await pumpData(tester);
      expect(find.byKey(const Key('player_gw_sheet')), findsOneWidget);
      expect(tester.widget<Text>(find.byKey(const Key('player_gw_points'))).data, '20');
      expect(find.text('Assists'), findsOneWidget);
      expect(find.text('Player profile'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a bench player shows that they did not count', (tester) async {
      await linked(tester);
      await go(tester, '/manager/1234567');
      await tester.scrollUntilVisible(find.byKey(const Key('slot_385')), 300,
          scrollable: find.byType(Scrollable).last);
      await settle(tester);
      await tester.tap(find.byKey(const Key('slot_385')));
      await pumpData(tester);
      expect(tester.widget<Text>(find.byKey(const Key('player_gw_points'))).data, '11');
      expect(find.text('On the bench · not counted'), findsOneWidget);
    });
  });
}
