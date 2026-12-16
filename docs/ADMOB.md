# AdMob configuration

All ad logic lives in `lib/ads/`:
* `ad_manager.dart` is the single controller for consent, loading, showing and
  frequency caps.
* `ad_widgets.dart` holds `AdaptiveBanner` and `ProtectedFlow`.
* `reward_gate.dart` explains a reward before the ad and grants it only on SDK
  confirmation.
* `lib/core/config/ad_config.dart` holds the IDs and caps.

## This app's AdMob IDs (configured)

| Format | Production unit |
|---|---|
| App ID (manifest, release) | `ca-app-pub-7333057565331280~8499411191` |
| Banner (adaptive) | `ca-app-pub-7333057565331280/1139795926` |
| Interstitial | `ca-app-pub-7333057565331280/5927062050` |
| App open | `ca-app-pub-7333057565331280/6008979226` |
| Rewarded | `ca-app-pub-7333057565331280/2261305908` |

These are the defaults in `lib/core/config/ad_config.dart` and
`android/app/build.gradle.kts`. Unit IDs are not secrets (they ship inside every APK).

## Which ads a build requests

| Build | App ID | Ad units |
|---|---|---|
| `flutter run` / debug / profile | Google sample | Google **test** units, always |
| Release with `--dart-define=ADMOB_TEST_ADS=true` | Production | Google **test** units |
| Release (store build) | Production | **Production** units |

Use `ADMOB_TEST_ADS=true` for every release APK you install to test. Only the
AAB uploaded to Play is built without it. Never click ads in a build that shows
production ads: add your phone as a **test device** in AdMob (Settings → Test devices)
before installing a store build.

Google's test units:

| Format | Test unit |
|---|---|
| Banner (adaptive) | `ca-app-pub-3940256099942544/9214589741` |
| Interstitial | `ca-app-pub-3940256099942544/1033173712` |
| App open | `ca-app-pub-3940256099942544/9257395921` |
| Rewarded | `ca-app-pub-3940256099942544/5224354917` |
| App ID (manifest, debug) | `ca-app-pub-3940256099942544~3347511713` |

## Builds
```bash
# Testing APKs (test ads only)
flutter build apk --release --dart-define=ADMOB_TEST_ADS=true
# Store bundle (production ads)
flutter build appbundle --release
```
Any unit can still be overridden with `--dart-define=ADMOB_BANNER_ID=…` (and
`ADMOB_INTERSTITIAL_ID`, `ADMOB_APP_OPEN_ID`, `ADMOB_REWARDED_ID`), and the App ID with
`-PadmobAppId=…` or env `ADMOB_APP_ID`. The App ID and the units must belong to the
same AdMob app.

## Still to do in the AdMob console
1. Publish `app-ads.txt` at the root of the developer website listed in Play Console:
   ```
   google.com, pub-7333057565331280, DIRECT, f08c47fec0942fa0
   ```
2. In AdMob → Privacy & messaging, create a **GDPR** message, and a **US state
   regulations** message if you need it. The app shows it through Google's User
   Messaging Platform before any ad request.
3. Link the AdMob app to the Play listing once the app is published.

To ship without ads, use `--dart-define=ADS_ENABLED=false`.

## Placement and policy

| Format | Where | Rules |
|---|---|---|
| Banner | Players list, Fixtures, Statistics, League standings | Adaptive anchored size; takes no space until an ad has loaded |
| Interstitial | After every 5th player-profile visit (a natural break) | Never in the first 2 min of a session; 5 min between interstitials; 3 min between any full-screen ads |
| App open | Returning to the app after at least 45 s in the background | Never on cold start or during onboarding; ads expire after 4 h; 30 min cooldown |
| Rewarded | Optional: extra comparison slots (5 instead of 3) and the Insights tab, for 24 h | The reward is explained first; it is granted only from `onUserEarnedReward`; essential features are never gated |

No full-screen ad is ever shown:
* before onboarding is completed, or before the first frame
* during sign-in, transfers or live tracking (`ProtectedFlow`)
* on top of another full-screen ad

Consent: `ConsentInformation.requestConsentInfoUpdate` →
`ConsentForm.loadAndShowConsentFormIfRequired` → `MobileAds.initialize()` runs only
if `canRequestAds()` is true. When privacy options are required, Settings shows an
**Ad privacy choices** entry.

The policy rules are unit-tested with an injected clock (`test/unit/ads_policy_test.dart`).
