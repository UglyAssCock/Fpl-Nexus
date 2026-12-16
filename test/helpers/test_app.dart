import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nexus_xi/ads/ad_manager.dart';
import 'package:nexus_xi/ads/ad_providers.dart';
import 'package:nexus_xi/app.dart';
import 'package:nexus_xi/core/cache/cache_store.dart';
import 'package:nexus_xi/core/network/api_client.dart';
import 'package:nexus_xi/core/storage/secure_store.dart';
import 'package:nexus_xi/core/storage/settings_store.dart';
import 'package:nexus_xi/data/repositories/fpl_repository.dart';
import 'package:nexus_xi/state/core_providers.dart';
import 'package:nexus_xi/state/data_providers.dart';

import 'fake_http.dart';
import 'fixtures.dart';

/// Ad manager that never touches the Google Mobile Ads SDK.
class NoopAdManager extends AdManager {
  int initialiseCalls = 0;
  @override
  Future<void> initialise() async => initialiseCalls++;
}

class TestEnv {
  TestEnv({bool onboardingDone = true, Map<String, Object> settings = const {}})
      : store = MemoryKeyValueStore() {
    store.set('onboarding_done', onboardingDone);
    // No network images in tests: use the drawn badges and kits.
    store.set('official_images', false);
    settings.forEach(store.set);
  }

  final MemoryKeyValueStore store;
  final ads = NoopAdManager();
  final http = FakeAdapter((o) => FakeResponse(404, '"Not found."'));

  List<Override> get overrides => [
        keyValueStoreProvider.overrideWithValue(store),
        cacheStoreProvider.overrideWithValue(MemoryCacheStore()),
        secretStoreProvider.overrideWithValue(MemorySecretStore()),
        apiClientProvider.overrideWithValue(ApiClient(dio: fakeDio(http), maxRetries: 0)),
        adManagerProvider.overrideWithValue(ads),
        bootstrapProvider.overrideWith((ref) async => Fetched(loadBootstrap(), DateTime.now())),
        fixturesProvider.overrideWith((ref) async => Fetched(loadFixtures(), DateTime.now())),
      ];

  Future<void> pumpApp(WidgetTester tester, {Size size = const Size(412, 915)}) async {
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      overrides: overrides,
      child: const NexusApp(),
    ));
    await settle(tester);
  }
}

/// pumpAndSettle never finishes with live countdowns/shimmers; pump a few
/// frames instead.
Future<void> settle(WidgetTester tester, [int frames = 8]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

/// Scrolls [finder] to the middle of its scroll view (clear of the bottom
/// navigation bar) and taps it.
Future<void> tapCentered(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200);
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await settle(tester, 3);
  await tester.tap(finder);
  await settle(tester);
}
