import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/ads/ad_manager.dart';
import 'package:nexus_xi/core/config/ad_config.dart';

void main() {
  late DateTime now;
  late AdManager ads;

  setUp(() {
    now = DateTime(2026, 12, 16, 12);
    ads = AdManager(clock: () => now)..appReady = true;
  });

  test('development builds only ever use Google test ad units', () {
    expect(AdConfig.usingTestIds, isTrue);
    for (final id in [AdConfig.bannerId, AdConfig.interstitialId, AdConfig.appOpenId, AdConfig.rewardedId]) {
      expect(id, startsWith('ca-app-pub-3940256099942544/'));
    }
  });

  test('production units belong to this app\'s AdMob account', () {
    for (final id in [AdConfig.prodBanner, AdConfig.prodInterstitial, AdConfig.prodAppOpen, AdConfig.prodRewarded]) {
      expect(id, startsWith('ca-app-pub-7333057565331280/'));
    }
    expect({AdConfig.prodBanner, AdConfig.prodInterstitial, AdConfig.prodAppOpen, AdConfig.prodRewarded}, hasLength(4));
  });

  test('no interstitial right after launch (session grace)', () {
    expect(ads.canShowInterstitialNow(), isFalse);
    now = now.add(AdConfig.sessionGrace + const Duration(seconds: 1));
    expect(ads.canShowInterstitialNow(), isTrue);
  });

  test('no full-screen ads before the UI is ready (onboarding)', () {
    ads.appReady = false;
    now = now.add(const Duration(hours: 1));
    expect(ads.canShowInterstitialNow(), isFalse);
    expect(ads.canShowAppOpenNow(), isFalse);
  });

  test('protected flows (sign-in, transfers, live) block full-screen ads, nesting-safe', () {
    now = now.add(const Duration(hours: 1));
    ads.enterProtectedFlow();
    ads.enterProtectedFlow();
    expect(ads.canShowInterstitialNow(), isFalse);
    expect(ads.canShowAppOpenNow(), isFalse);
    ads.exitProtectedFlow();
    expect(ads.inProtectedFlow, isTrue);
    ads.exitProtectedFlow();
    expect(ads.canShowInterstitialNow(), isTrue);
    ads.exitProtectedFlow(); // extra exit must not underflow
    expect(ads.inProtectedFlow, isFalse);
  });

  test('interstitial frequency cap', () {
    now = now.add(const Duration(hours: 1));
    ads.debugRecordShown(interstitial: true);
    now = now.add(AdConfig.fullScreenCooldown + const Duration(seconds: 1));
    expect(ads.canShowInterstitialNow(), AdConfig.interstitialCooldown <= AdConfig.fullScreenCooldown);
    now = now.add(AdConfig.interstitialCooldown);
    expect(ads.canShowInterstitialNow(), isTrue);
  });

  test('app-open ads respect their own cooldown and the shared full-screen gap', () {
    now = now.add(const Duration(hours: 1));
    expect(ads.canShowAppOpenNow(), isTrue);
    ads.debugRecordShown(appOpen: true);
    now = now.add(const Duration(minutes: 10));
    expect(ads.canShowAppOpenNow(), isFalse);
    now = now.add(AdConfig.appOpenCooldown);
    expect(ads.canShowAppOpenNow(), isTrue);
    ads.debugRecordShown(interstitial: true);
    expect(ads.canShowAppOpenNow(), isFalse, reason: 'never two full-screen ads back to back');
  });

  test('loaded app-open ads expire', () {
    ads.debugSetAppOpenLoadedAt(now);
    expect(ads.appOpenExpiredForTest, isFalse);
    now = now.add(AdConfig.appOpenExpiry + const Duration(minutes: 1));
    expect(ads.appOpenExpiredForTest, isTrue);
  });

  test('without a loaded ad nothing is shown and rewards are never granted', () async {
    now = now.add(const Duration(hours: 1));
    expect(ads.showInterstitialIfAllowed(), isFalse);
    expect(await ads.showRewarded(), isFalse);
  });
}
