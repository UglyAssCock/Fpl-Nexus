import 'package:flutter/foundation.dart';

/// AdMob unit IDs.
///
/// * Debug and profile builds always use Google's public *test* units.
/// * Release builds use this app's production units ([prodBanner] etc.),
///   unless `--dart-define=ADMOB_TEST_ADS=true` is passed. Use that flag for
///   every release APK that is installed for testing, so production ads are
///   never requested (or clicked) during development.
/// * Any unit can be overridden at build time, e.g.
///   `--dart-define=ADMOB_BANNER_ID=ca-app-pub-xxx/yyy`.
///
/// The AdMob *application* ID lives in AndroidManifest.xml via the
/// `admobAppId` manifest placeholder (see android/app/build.gradle.kts).
class AdConfig {
  AdConfig._();

  // Official Google sample/test unit IDs for Android.
  static const String testBanner = 'ca-app-pub-3940256099942544/9214589741';
  static const String testInterstitial =
      'ca-app-pub-3940256099942544/1033173712';
  static const String testAppOpen = 'ca-app-pub-3940256099942544/9257395921';
  static const String testRewarded = 'ca-app-pub-3940256099942544/5224354917';

  // This app's production units (AdMob app ca-app-pub-7333057565331280~8499411191).
  static const String prodBanner = String.fromEnvironment('ADMOB_BANNER_ID',
      defaultValue: 'ca-app-pub-7333057565331280/1139795926');
  static const String prodInterstitial = String.fromEnvironment(
      'ADMOB_INTERSTITIAL_ID',
      defaultValue: 'ca-app-pub-7333057565331280/5927062050');
  static const String prodAppOpen = String.fromEnvironment('ADMOB_APP_OPEN_ID',
      defaultValue: 'ca-app-pub-7333057565331280/6008979226');
  static const String prodRewarded = String.fromEnvironment(
      'ADMOB_REWARDED_ID',
      defaultValue: 'ca-app-pub-7333057565331280/2261305908');

  /// Forces Google's test units even in a release build.
  static const bool forceTestAds =
      bool.fromEnvironment('ADMOB_TEST_ADS', defaultValue: false);

  /// Ads can be switched off entirely for a build (useful for screenshots).
  static const bool adsEnabled =
      bool.fromEnvironment('ADS_ENABLED', defaultValue: true);

  static bool get useProduction => kReleaseMode && !forceTestAds;

  static String _pick(String prod, String test) =>
      (useProduction && prod.isNotEmpty) ? prod : test;

  static String get bannerId => _pick(prodBanner, testBanner);
  static String get interstitialId => _pick(prodInterstitial, testInterstitial);
  static String get appOpenId => _pick(prodAppOpen, testAppOpen);
  static String get rewardedId => _pick(prodRewarded, testRewarded);

  static bool get usingTestIds =>
      bannerId == testBanner ||
      interstitialId == testInterstitial ||
      appOpenId == testAppOpen ||
      rewardedId == testRewarded;

  // ---- Frequency policy -------------------------------------------------
  /// Minimum gap between any two full-screen ads.
  static const Duration fullScreenCooldown = Duration(minutes: 3);

  /// Minimum gap between interstitials specifically.
  static const Duration interstitialCooldown = Duration(minutes: 5);

  /// No interstitial during the first part of a session.
  static const Duration sessionGrace = Duration(minutes: 2);

  /// Player profiles viewed before an interstitial is considered.
  static const int profileViewsPerInterstitial = 5;

  /// App-open ads: minimum time in background before showing on return.
  static const Duration appOpenMinBackground = Duration(seconds: 45);

  /// App-open ads expire four hours after load (Google guidance).
  static const Duration appOpenExpiry = Duration(hours: 4);

  /// Minimum gap between two app-open ads.
  static const Duration appOpenCooldown = Duration(minutes: 30);

  /// Duration of a rewarded unlock.
  static const Duration rewardDuration = Duration(hours: 24);
}
