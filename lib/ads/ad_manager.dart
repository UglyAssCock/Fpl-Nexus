import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../core/config/ad_config.dart';

/// Centralised AdMob controller.
///
/// Responsibilities:
/// * Gathers consent through Google's User Messaging Platform (UMP) before
///   the SDK is initialised or any ad is requested (GDPR / US states).
/// * Loads at most one instance of each full-screen format at a time.
/// * Enforces frequency caps and "never interrupt" rules: no full-screen ad
///   during onboarding, sign-in, transfers or live tracking (see
///   [enterProtectedFlow]).
/// * Grants rewards only from the SDK's `onUserEarnedReward` callback.
class AdManager {
  AdManager({DateTime Function()? clock}) : _now = clock ?? DateTime.now {
    _sessionStart = _now();
  }

  final DateTime Function() _now;

  bool _initialised = false;
  bool _initialising = false;
  bool _canRequestAds = false;
  bool _privacyOptionsRequired = false;

  late final DateTime _sessionStart;
  DateTime? _lastFullScreen;
  DateTime? _lastInterstitial;
  DateTime? _lastAppOpen;
  DateTime? _backgroundedAt;
  bool _fullScreenShowing = false;
  int _protectedDepth = 0;
  int _profileViews = 0;

  /// Set to false until onboarding completes.
  bool appReady = false;

  InterstitialAd? _interstitial;
  bool _interstitialLoading = false;
  AppOpenAd? _appOpen;
  DateTime? _appOpenLoadedAt;
  bool _appOpenLoading = false;
  RewardedAd? _rewarded;
  bool _rewardedLoading = false;

  final ValueNotifier<bool> rewardedReady = ValueNotifier(false);

  bool get enabled => AdConfig.adsEnabled && _initialised && _canRequestAds;
  bool get privacyOptionsRequired => _privacyOptionsRequired;
  bool get isInitialised => _initialised;

  // ------------------------------------------------------------ lifecycle

  /// Requests consent information and initialises the SDK. Safe to call
  /// multiple times.
  Future<void> initialise() async {
    if (!AdConfig.adsEnabled || _initialised || _initialising) return;
    _initialising = true;
    try {
      await _gatherConsent();
      _canRequestAds = await ConsentInformation.instance.canRequestAds();
      if (!_canRequestAds) return;
      await MobileAds.instance.initialize();
      _initialised = true;
      _loadInterstitial();
      _loadAppOpen();
      _loadRewarded();
    } catch (e) {
      debugPrint('AdManager init failed: $e');
    } finally {
      _initialising = false;
    }
  }

  Future<void> _gatherConsent() {
    final done = Completer<void>();
    ConsentInformation.instance.requestConsentInfoUpdate(
      ConsentRequestParameters(),
      () async {
        await ConsentForm.loadAndShowConsentFormIfRequired((formError) {
          if (formError != null) debugPrint('Consent form: ${formError.message}');
        });
        final status =
            await ConsentInformation.instance.getPrivacyOptionsRequirementStatus();
        _privacyOptionsRequired =
            status == PrivacyOptionsRequirementStatus.required;
        if (!done.isCompleted) done.complete();
      },
      (error) {
        debugPrint('Consent info update failed: ${error.message}');
        if (!done.isCompleted) done.complete();
      },
    );
    return done.future.timeout(const Duration(seconds: 12), onTimeout: () {});
  }

  /// Opens the UMP privacy options form (Settings → Ad privacy choices).
  Future<void> showPrivacyOptions() async {
    await ConsentForm.showPrivacyOptionsForm((e) {
      if (e != null) debugPrint('Privacy options: ${e.message}');
    });
    _canRequestAds = await ConsentInformation.instance.canRequestAds();
  }

  void onAppBackgrounded() => _backgroundedAt = _now();

  /// Called when the app returns to the foreground.
  void onAppForegrounded() {
    final bg = _backgroundedAt;
    _backgroundedAt = null;
    if (bg == null) return;
    if (_now().difference(bg) < AdConfig.appOpenMinBackground) return;
    showAppOpenIfAvailable();
  }

  // --------------------------------------------------------- protection

  /// Marks the start of a flow that must never be interrupted by a
  /// full-screen ad (sign-in, transfers, live tracking, onboarding).
  void enterProtectedFlow() => _protectedDepth++;
  void exitProtectedFlow() {
    if (_protectedDepth > 0) _protectedDepth--;
  }

  bool get inProtectedFlow => _protectedDepth > 0;

  // ------------------------------------------------------- policy checks

  @visibleForTesting
  bool canShowInterstitialNow() {
    if (!appReady || inProtectedFlow || _fullScreenShowing) return false;
    final now = _now();
    if (now.difference(_sessionStart) < AdConfig.sessionGrace) return false;
    if (_lastFullScreen != null &&
        now.difference(_lastFullScreen!) < AdConfig.fullScreenCooldown) {
      return false;
    }
    if (_lastInterstitial != null &&
        now.difference(_lastInterstitial!) < AdConfig.interstitialCooldown) {
      return false;
    }
    return true;
  }

  @visibleForTesting
  bool canShowAppOpenNow() {
    if (!appReady || inProtectedFlow || _fullScreenShowing) return false;
    final now = _now();
    if (_lastFullScreen != null &&
        now.difference(_lastFullScreen!) < AdConfig.fullScreenCooldown) {
      return false;
    }
    if (_lastAppOpen != null &&
        now.difference(_lastAppOpen!) < AdConfig.appOpenCooldown) {
      return false;
    }
    return true;
  }

  /// Records that a full-screen ad of [kind] was just shown, exactly as the
  /// show paths do. Lets tests exercise the frequency caps without the SDK.
  @visibleForTesting
  void debugRecordShown({bool interstitial = false, bool appOpen = false}) {
    final now = _now();
    _lastFullScreen = now;
    if (interstitial) _lastInterstitial = now;
    if (appOpen) _lastAppOpen = now;
  }

  @visibleForTesting
  bool get appOpenExpiredForTest => _appOpenExpired;

  @visibleForTesting
  void debugSetAppOpenLoadedAt(DateTime? t) => _appOpenLoadedAt = t;

  bool get _appOpenExpired =>
      _appOpenLoadedAt == null ||
      _now().difference(_appOpenLoadedAt!) > AdConfig.appOpenExpiry;

  // ------------------------------------------------------- interstitial

  void _loadInterstitial() {
    if (!enabled || _interstitial != null || _interstitialLoading) return;
    _interstitialLoading = true;
    InterstitialAd.load(
      adUnitId: AdConfig.interstitialId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialLoading = false;
          _interstitial = ad;
        },
        onAdFailedToLoad: (err) {
          _interstitialLoading = false;
          debugPrint('Interstitial failed: ${err.message}');
        },
      ),
    );
  }

  /// Counts a player-profile view; after several, an interstitial may be
  /// shown at the natural break (when the profile is closed).
  void onPlayerProfileClosed() {
    _profileViews++;
    if (_profileViews >= AdConfig.profileViewsPerInterstitial) {
      if (showInterstitialIfAllowed()) _profileViews = 0;
    }
  }

  /// Shows an interstitial if one is loaded and policy allows. Returns true
  /// if shown.
  bool showInterstitialIfAllowed() {
    final ad = _interstitial;
    if (!enabled || ad == null || !canShowInterstitialNow()) {
      _loadInterstitial();
      return false;
    }
    _interstitial = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _fullScreenShowing = true,
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadInterstitial();
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadInterstitial();
      },
    );
    final now = _now();
    _lastInterstitial = now;
    _lastFullScreen = now;
    ad.show();
    return true;
  }

  // ------------------------------------------------------------ app open

  void _loadAppOpen() {
    if (!enabled || _appOpenLoading) return;
    if (_appOpen != null && !_appOpenExpired) return;
    _appOpen?.dispose();
    _appOpen = null;
    _appOpenLoading = true;
    AppOpenAd.load(
      adUnitId: AdConfig.appOpenId,
      request: const AdRequest(),
      adLoadCallback: AppOpenAdLoadCallback(
        onAdLoaded: (ad) {
          _appOpenLoading = false;
          _appOpen = ad;
          _appOpenLoadedAt = _now();
        },
        onAdFailedToLoad: (err) {
          _appOpenLoading = false;
          debugPrint('App open failed: ${err.message}');
        },
      ),
    );
  }

  bool showAppOpenIfAvailable() {
    final ad = _appOpen;
    if (!enabled || ad == null || _appOpenExpired || !canShowAppOpenNow()) {
      _loadAppOpen();
      return false;
    }
    _appOpen = null;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _fullScreenShowing = true,
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadAppOpen();
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        _fullScreenShowing = false;
        ad.dispose();
        _loadAppOpen();
      },
    );
    final now = _now();
    _lastAppOpen = now;
    _lastFullScreen = now;
    ad.show();
    return true;
  }

  // ------------------------------------------------------------ rewarded

  void _loadRewarded() {
    if (!enabled || _rewarded != null || _rewardedLoading) return;
    _rewardedLoading = true;
    RewardedAd.load(
      adUnitId: AdConfig.rewardedId,
      request: const AdRequest(),
      rewardedAdLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (ad) {
          _rewardedLoading = false;
          _rewarded = ad;
          rewardedReady.value = true;
        },
        onAdFailedToLoad: (err) {
          _rewardedLoading = false;
          rewardedReady.value = false;
          debugPrint('Rewarded failed: ${err.message}');
        },
      ),
    );
  }

  /// Ensures a rewarded ad is loading (call when a reward offer is shown).
  void prepareRewarded() => _loadRewarded();

  /// Shows a rewarded ad. Completes with `true` only if the SDK reports the
  /// reward was earned — closing or skipping the ad grants nothing.
  Future<bool> showRewarded() async {
    final ad = _rewarded;
    if (!enabled || ad == null || _fullScreenShowing) {
      _loadRewarded();
      return false;
    }
    _rewarded = null;
    rewardedReady.value = false;
    final result = Completer<bool>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdShowedFullScreenContent: (_) => _fullScreenShowing = true,
      onAdDismissedFullScreenContent: (ad) {
        _fullScreenShowing = false;
        ad.dispose();
        if (!result.isCompleted) result.complete(earned);
        _loadRewarded();
      },
      onAdFailedToShowFullScreenContent: (ad, err) {
        _fullScreenShowing = false;
        ad.dispose();
        if (!result.isCompleted) result.complete(false);
        _loadRewarded();
      },
    );
    _lastFullScreen = _now();
    await ad.show(onUserEarnedReward: (ad, reward) => earned = true);
    return result.future;
  }

  void dispose() {
    _interstitial?.dispose();
    _appOpen?.dispose();
    _rewarded?.dispose();
    rewardedReady.dispose();
  }
}
