// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
// Renders store-style screenshots of the main screens with real fonts and
// real (anonymised) FPL sample data. Run with:
//   flutter test screenshots_test --update-goldens
// Output: docs/screenshots/*.png
import 'dart:io';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../test/helpers/fake_http.dart';
import '../test/helpers/fixtures.dart';
import '../test/helpers/test_app.dart';

Future<void> _loadFonts() async {
  const dir = '/opt/sdk/flutter/bin/cache/artifacts/material_fonts';
  final sdk = Platform.environment['FLUTTER_ROOT'];
  final base = sdk != null ? '$sdk/bin/cache/artifacts/material_fonts' : dir;
  Future<ByteData> f(String n) async => ByteData.view((await File('$base/$n').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black', 'Light']) {
    roboto.addFont(f('Roboto-$w.ttf'));
  }
  await roboto.load();
  // Text styles without an explicit family fall back to the test font;
  // map that to Roboto too (on Android the system default is Roboto).
  final fallback = FontLoader('FlutterTest');
  for (final w in ['Regular', 'Medium', 'Bold', 'Black']) {
    fallback.addFont(f('Roboto-$w.ttf'));
  }
  await fallback.load();
  // The app's bundled brand fonts.
  Future<ByteData> a(String n) async =>
      ByteData.view((await File('assets/fonts/$n').readAsBytes()).buffer);
  final archivo = FontLoader('Archivo');
  for (final w in [400, 500, 600, 700, 800, 900]) {
    archivo.addFont(a('Archivo-$w.ttf'));
  }
  await archivo.load();
  await (FontLoader('ArchivoBlack')..addFont(a('ArchivoBlack-Regular.ttf'))).load();
  final icons = FontLoader('MaterialIcons')..addFont(f('MaterialIcons-Regular.otf'));
  await icons.load();
}

FakeResponse _serve(RequestOptions o) {
  final p = o.path;
  if (RegExp(r'/entry/\d+/$').hasMatch(p)) return FakeResponse(200, fixtureText('entry.json'));
  if (p.endsWith('/history/')) return FakeResponse(200, fixtureText('entry_history.json'));
  if (p.contains('/picks/')) return FakeResponse(200, fixtureText('picks_gw15.json'));
  if (p.endsWith('/transfers/')) return FakeResponse(200, fixtureText('transfers.json'));
  if (p.contains('/event/') && p.endsWith('/live/')) return FakeResponse(200, fixtureText('live_gw15.json'));
  if (p.contains('/element-summary/')) return FakeResponse(200, fixtureText('element_summary.json'));
  if (p.contains('/leagues-classic/')) return FakeResponse(200, fixtureText('classic_standings.json'));
  if (p == '/dream-team/') return FakeResponse(200, fixtureText('dream_team_season.json'));
  if (p.startsWith('/dream-team/')) return FakeResponse(200, fixtureText('dream_team_gw15.json'));
  if (p.contains('most-valuable')) return FakeResponse(200, fixtureText('most_valuable.json'));
  if (p.contains('best-classic')) return FakeResponse(200, fixtureText('best_leagues.json'));
  return FakeResponse(404, '"Not found."');
}

void main() {
  setUpAll(_loadFonts);

  const size = Size(412, 892);

  Future<TestEnv> boot(WidgetTester tester,
      {bool dark = false, bool onboarding = true, bool accounts = false}) async {
    final env = TestEnv(onboardingDone: onboarding, settings: {
      'manager_id': 1234567,
      if (accounts)
        'accounts_v1': '[{"id":1234567,"team":"Test XI","manager":"Test Manager"},'
            '{"id":2345678,"team":"Midweek Mavericks","manager":"Sam Rivera"},'
            '{"id":3456789,"team":"Bench Boost Bandits","manager":"Alex Kim"},'
            '{"id":4567890,"team":"Office League Hopes","manager":"Jo Patel"}]',
      if (dark) 'theme_mode': ThemeMode.dark.index,
    });
    env.http.handler = _serve;
    await tester.runAsync(() => env.pumpApp(tester, size: size));
    await settle(tester, 15);
    return env;
  }

  Future<void> shot(WidgetTester tester, String name) async {
    // Let fake HTTP responses (real async) complete, then render.
    for (var i = 0; i < 3; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await settle(tester, 6);
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('../docs/screenshots/$name.png'));
  }

  Future<void> go(WidgetTester tester, String route) async {
    final ctx = tester.element(find.byType(Navigator).first);
    GoRouter.of(ctx).go(route);
    await settle(tester, 4);
  }

  Future<void> push(WidgetTester tester, String route) async {
    final ctx = tester.element(find.byType(Navigator).first);
    GoRouter.of(ctx).push(route);
    await settle(tester, 4);
  }

  testWidgets('01 onboarding', (t) async {
    await boot(t, onboarding: false);
    await shot(t, '01_onboarding');
  });
  testWidgets('02 home', (t) async {
    await boot(t);
    await shot(t, '02_home');
  });
  testWidgets('02b home scrolled', (t) async {
    await boot(t);
    await t.drag(find.byType(ListView).first, const Offset(0, -560));
    await settle(t, 4);
    await shot(t, '02b_home_scrolled');
  });
  testWidgets('03 home dark', (t) async {
    await boot(t, dark: true);
    await shot(t, '03_home_dark');
  });
  testWidgets('04 my team', (t) async {
    await boot(t);
    await go(t, '/team');
    await shot(t, '04_my_team');
  });
  testWidgets('05 players', (t) async {
    await boot(t);
    await go(t, '/players');
    await shot(t, '05_players');
  });
  testWidgets('06 player profile', (t) async {
    await boot(t);
    final id = loadPicks().captain!.element;
    await push(t, '/player/$id');
    await shot(t, '06_player_profile');
  });
  testWidgets('07 fixtures', (t) async {
    await boot(t);
    await go(t, '/fixtures');
    await shot(t, '07_fixtures');
  });
  testWidgets('08 fixture difficulty', (t) async {
    await boot(t);
    await go(t, '/fixtures');
    await t.tap(find.text('Difficulty'));
    await settle(t, 10);
    await shot(t, '08_difficulty');
  });
  testWidgets('09 live', (t) async {
    await boot(t);
    await push(t, '/live');
    await shot(t, '09_live');
  });
  testWidgets('10 statistics', (t) async {
    await boot(t);
    await push(t, '/stats');
    await shot(t, '10_statistics');
  });
  testWidgets('11 history', (t) async {
    await boot(t);
    await push(t, '/history');
    await shot(t, '11_history');
  });
  testWidgets('12 transfers', (t) async {
    await boot(t);
    await go(t, '/transfers');
    await shot(t, '12_transfers');
  });
  testWidgets('13 more', (t) async {
    await boot(t);
    await go(t, '/more');
    await shot(t, '13_more');
  });
  testWidgets('14 settings dark', (t) async {
    await boot(t, dark: true);
    await push(t, '/settings');
    await shot(t, '14_settings_dark');
  });
  testWidgets('15 exit dialog', (t) async {
    await boot(t);
    await t.binding.handlePopRoute();
    await settle(t, 10);
    await shot(t, '15_exit_dialog');
  });
  testWidgets('16 league', (t) async {
    await boot(t);
    await push(t, '/league/314');
    await shot(t, '16_league');
  });
  testWidgets('17 premier league table', (t) async {
    await boot(t);
    await push(t, '/table');
    await t.tap(find.byKey(const Key('table_row_ARS')));
    await settle(t, 4);
    await shot(t, '17_table');
  });
  testWidgets('18 accounts', (t) async {
    await boot(t, accounts: true);
    await push(t, '/accounts');
    await shot(t, '18_accounts');
  });
  testWidgets('19 account switcher', (t) async {
    await boot(t, accounts: true);
    for (var i = 0; i < 3; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
      await settle(t, 6);
    }
    await t.tap(find.byKey(const Key('home_account_switcher')));
    await settle(t, 20);
    await shot(t, '19_account_switcher');
  });
  testWidgets('20 performance explorer', (t) async {
    await boot(t);
    final id = loadPicks().captain!.element;
    await push(t, '/player/$id');
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await settle(t, 6);
    final explorer = find.byKey(const Key('performance_explorer'));
    await t.scrollUntilVisible(explorer, 300);
    await Scrollable.ensureVisible(t.element(explorer), alignment: 0.05);
    await settle(t, 4);
    await shot(t, '20_performance_explorer');
  });

  testWidgets('21 cups', (t) async {
    await boot(t);
    await go(t, '/leagues');
    await t.tap(find.byKey(const Key('tab_cups')));
    await settle(t, 6);
    await shot(t, '21_cups');
  });
  testWidgets('22 league race', (t) async {
    await boot(t);
    await push(t, '/league/314');
    await shot(t, '22a_league_months');
    await t.tap(find.byKey(const Key('league_tab_race')));
    await shot(t, '22b_league_race');
    await t.tap(find.byKey(const Key('league_tab_movement')));
    await shot(t, '22c_league_movement');
  });
  testWidgets('23 match centre', (t) async {
    await boot(t);
    await push(t, '/match/145');
    await shot(t, '23a_match_facts');
    await t.tap(find.byKey(const Key('match_tab_lineups')));
    await shot(t, '23b_match_lineups');
    await t.tap(find.byKey(const Key('match_tab_stats')));
    await shot(t, '23c_match_stats');
  });
  testWidgets('24 gameweek summary', (t) async {
    await boot(t);
    await push(t, '/gameweek?gw=15');
    await shot(t, '24a_gameweek_summary');
    await t.tap(find.byKey(const Key('gw_chip_season')));
    await shot(t, '24b_team_of_season');
  });
  testWidgets('25 price changes', (t) async {
    await boot(t);
    await push(t, '/prices');
    await shot(t, '25_price_changes');
  });
  testWidgets('26 injuries', (t) async {
    await boot(t);
    await push(t, '/injuries');
    await shot(t, '26a_injuries');
    await t.tap(find.byKey(const Key('inj_tab_teams')));
    await shot(t, '26b_injuries_by_club');
  });
  testWidgets('27 most valuable', (t) async {
    await boot(t);
    await push(t, '/most-valuable');
    await shot(t, '27_most_valuable');
  });
  testWidgets('28 compare managers', (t) async {
    await boot(t);
    await push(t, '/managers/compare?ids=1234567,54837&gw=15');
    await shot(t, '28_compare_managers');
  });
  testWidgets('29 manager', (t) async {
    await boot(t);
    await push(t, '/manager/1234567');
    await shot(t, '29_manager');
  });
  testWidgets('30 my team points', (t) async {
    await boot(t);
    await go(t, '/team');
    await t.tap(find.byKey(const Key('tab_gw_points')));
    await settle(t, 4);
    await shot(t, '30a_my_team_points');
    await t.ensureVisible(find.byKey(const Key('slot_411')));
    await settle(t, 4);
    await t.tap(find.byKey(const Key('slot_411')));
    await shot(t, '30b_player_gw_sheet');
  });
}
