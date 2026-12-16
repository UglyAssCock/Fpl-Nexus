import 'package:flutter/foundation.dart';

/// AdMob unit IDs.
///
/// Google's public *test* IDs are used unless production IDs are supplied at
/// build time AND the build is a release build, e.g.:
///
/// ```
/// flutter build appbundle --release \
///   --dart-define=ADMOB_BANNER_ID=ca-app-pub-xxx/yyy \
///   --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-xxx/yyy \
///   --dart-define=ADMOB_APP_OPEN_ID=ca-app-pub-xxx/yyy \
///   --dart-define=ADMOB_REWARDED_ID=ca-app-pub-xxx/yyy
/// ```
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

  static const String _prodBanner = String.fromEnvironment('ADMOB_BANNER_ID');
  static const String _prodInterstitial =
      String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
  static const String _prodAppOpen = String.fromEnvironment('ADMOB_APP_OPEN_ID');
  static const String _prodRewarded =
      String.fromEnvironment('ADMOB_REWARDED_ID');

  /// Ads can be switched off entirely for a build (useful for screenshots).
  static const bool adsEnabled =
      bool.fromEnvironment('ADS_ENABLED', defaultValue: true);

  static String _pick(String prod, String test) =>
      (kReleaseMode && prod.isNotEmpty) ? prod : test;

  static String get bannerId => _pick(_prodBanner, testBanner);
  static String get interstitialId =>
      _pick(_prodInterstitial, testInterstitial);
  static String get appOpenId => _pick(_prodAppOpen, testAppOpen);
  static String get rewardedId => _pick(_prodRewarded, testRewarded);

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
