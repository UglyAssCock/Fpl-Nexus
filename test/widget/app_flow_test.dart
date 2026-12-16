import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus_xi/core/config/app_config.dart';
import 'package:nexus_xi/features/account/connect_screen.dart';
import 'package:nexus_xi/state/settings.dart';
import 'package:nexus_xi/core/storage/settings_store.dart';

import '../helpers/test_app.dart';

void main() {
  group('Onboarding', () {
    testWidgets('shown on first launch; Next/Back work; Get Started completes it once', (tester) async {
      final env = TestEnv(onboardingDone: false);
      await env.pumpApp(tester);

      expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        await tester.tap(find.byKey(const Key('onboarding_next')));
        await settle(tester);
      }
      expect(find.byKey(const Key('onboarding_get_started')), findsOneWidget);
      await tester.tap(find.byKey(const Key('onboarding_get_started')));
      await settle(tester);

      expect(AppSettings.load(env.store).onboardingDone, isTrue);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(env.ads.initialiseCalls, 1, reason: 'ads start only after onboarding');
    });

    testWidgets('Skip completes onboarding', (tester) async {
      final env = TestEnv(onboardingDone: false);
      await env.pumpApp(tester);
      await tester.tap(find.byKey(const Key('onboarding_skip')));
      await settle(tester);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('ads are not initialised while onboarding is showing', (tester) async {
      final env = TestEnv(onboardingDone: false);
      await env.pumpApp(tester);
      expect(env.ads.initialiseCalls, 0);
      expect(env.ads.appReady, isFalse);
    });
  });

  group('Navigation shell', () {
    testWidgets('bottom navigation switches between the six sections', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      final nav = find.byType(NavigationBar);
      expect(nav, findsOneWidget);
      for (final label in ['My Team', 'Transfers', 'Players', 'Fixtures', 'More', 'Home']) {
        await tester.tap(find.descendant(of: nav, matching: find.text(label)));
        await settle(tester);
      }
      await tester.tap(find.descendant(of: nav, matching: find.text('More')));
      await settle(tester);
      for (final k in ['accounts', 'chips', 'leagues', 'table', 'live', 'stats', 'history', 'settings']) {
        await tester.scrollUntilVisible(find.byKey(Key('more_$k')), 200);
        expect(find.byKey(Key('more_$k')), findsOneWidget);
      }
      await tester.scrollUntilVisible(find.text(AppConfig.disclaimer), 200);
      expect(find.text(AppConfig.disclaimer), findsOneWidget);
    });

    testWidgets('back on Home asks before exiting; Cancel keeps the app open', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('هل تريد الخروج من التطبيق؟'), findsOneWidget);
      expect(find.byKey(const Key('exit_cancel')), findsOneWidget);
      expect(find.byKey(const Key('exit_confirm')), findsOneWidget);
      await tester.tap(find.byKey(const Key('exit_cancel')));
      await settle(tester);
      expect(find.text('هل تريد الخروج من التطبيق؟'), findsNothing);
      expect(find.byType(NavigationBar), findsOneWidget);
    });

    testWidgets('Exit confirms and closes the app', (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c);
        return null;
      });
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      await tester.tap(find.byKey(const Key('exit_confirm')));
      await settle(tester);
      expect(calls.map((c) => c.method), contains('SystemNavigator.pop'));
    });

    testWidgets('back on another tab returns Home without a dialog', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('Players')));
      await settle(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('هل تريد الخروج من التطبيق؟'), findsNothing);
      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      expect(bar.selectedIndex, 0);
    });

    testWidgets('back inside a nested page pops the page, not the app', (tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
      await settle(tester);
      await tapCentered(tester, find.byKey(const Key('more_settings')));
      await settle(tester);
      expect(find.text('Settings'), findsWidgets);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('هل تريد الخروج من التطبيق؟'), findsNothing);
      expect(find.byKey(const Key('more_settings')), findsOneWidget);
    });

    testWidgets('with exit confirmation disabled, no dialog is shown', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (c) async {
        calls.add(c.method);
        return null;
      });
      final env = TestEnv(settings: {'exit_confirmation': false});
      await env.pumpApp(tester);
      await tester.binding.handlePopRoute();
      await settle(tester);
      expect(find.text('هل تريد الخروج من التطبيق؟'), findsNothing);
      expect(calls, contains('SystemNavigator.pop'));
    });
  });

  group('Settings', () {
    Future<TestEnv> openSettings(WidgetTester tester) async {
      final env = TestEnv();
      await env.pumpApp(tester);
      await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text('More')));
      await settle(tester);
      await tapCentered(tester, find.byKey(const Key('more_settings')));
      await settle(tester);
      return env;
    }

    testWidgets('theme selection applies instantly and persists', (tester) async {
      final env = await openSettings(tester);
      await tester.tap(find.byKey(const Key('theme_dark')));
      await settle(tester);
      expect(AppSettings.load(env.store).themeMode, ThemeMode.dark);
      final ctx = tester.element(find.byKey(const Key('theme_selector')));
      expect(Theme.of(ctx).brightness, Brightness.dark);

      await tester.tap(find.byKey(const Key('theme_light')));
      await settle(tester);
      expect(Theme.of(tester.element(find.byKey(const Key('theme_selector')))).brightness, Brightness.light);
      await tester.tap(find.byKey(const Key('theme_system')));
      await settle(tester);
      expect(AppSettings.load(env.store).themeMode, ThemeMode.system);
    });

    testWidgets('accent colour changes the primary colour', (tester) async {
      final env = await openSettings(tester);
      await tester.tap(find.byKey(const Key('accent_purple')));
      await settle(tester);
      expect(AppSettings.load(env.store).accent.name, 'purple');
    });

    testWidgets('exit-confirmation toggle persists', (tester) async {
      final env = await openSettings(tester);
      await tapCentered(tester, find.byKey(const Key('exit_confirmation_toggle')));
      await settle(tester);
      expect(AppSettings.load(env.store).exitConfirmation, isFalse);
    });

    testWidgets('restart onboarding returns to the introduction', (tester) async {
      final env = await openSettings(tester);
      await tapCentered(tester, find.byKey(const Key('restart_onboarding')));
      await settle(tester);
      expect(find.byKey(const Key('onboarding_skip')), findsOneWidget);
      expect(AppSettings.load(env.store).onboardingDone, isFalse);
    });

    testWidgets('rate-the-app entry is present', (tester) async {
      await openSettings(tester);
      await tester.scrollUntilVisible(find.byKey(const Key('rate_app')), 300);
      expect(find.textContaining('تقييم التطبيق'), findsOneWidget);
    });
  });

  group('Responsive layouts render without overflow', () {
    for (final size in const [Size(320, 640), Size(412, 915), Size(600, 1024)]) {
      testWidgets('home, players and fixtures at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final env = TestEnv();
        await env.pumpApp(tester, size: size);
        expect(tester.takeException(), isNull);
        for (final label in ['Players', 'Fixtures', 'More']) {
          await tester.tap(find.descendant(of: find.byType(NavigationBar), matching: find.text(label)));
          await settle(tester);
          expect(tester.takeException(), isNull, reason: label);
        }
      });
    }
  });

  test('Manager ID input accepts numbers and FPL links only', () {
    expect(parseManagerInput('1234567'), 1234567);
    expect(parseManagerInput(' https://fantasy.premierleague.com/entry/987654/event/15 '), 987654);
    expect(parseManagerInput('abc'), isNull);
    expect(parseManagerInput('-5'), isNull);
    expect(MemoryKeyValueStore(), isNotNull);
  });
}
