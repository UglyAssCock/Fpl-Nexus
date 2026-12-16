# AdMob configuration

All ad logic lives in `lib/ads/`:
* `ad_manager.dart` is the single controller for consent, loading, showing and
  frequency caps.
* `ad_widgets.dart` holds `AdaptiveBanner` and `ProtectedFlow`.
* `reward_gate.dart` explains a reward before the ad and grants it only on SDK
  confirmation.
* `lib/core/config/ad_config.dart` holds the IDs and caps.

## Test IDs during development
Debug and profile builds **always** use Google's official test ad units, whatever is
configured. Release builds use your production units only when you pass them; any
unit you leave unset stays on the test ID.

| Format | Test unit |
|---|---|
| Banner (adaptive) | `ca-app-pub-3940256099942544/9214589741` |
| Interstitial | `ca-app-pub-3940256099942544/1033173712` |
| App open | `ca-app-pub-3940256099942544/9257395921` |
| Rewarded | `ca-app-pub-3940256099942544/5224354917` |
| App ID (manifest) | `ca-app-pub-3940256099942544~3347511713` |

## Adding your production IDs
1. In AdMob, create an Android app, then create **Banner**, **Interstitial**,
   **App open** and **Rewarded** ad units.
2. Build with them (see [BUILD.md](BUILD.md)):
   ```bash
   flutter build appbundle --release \
     -PadmobAppId=ca-app-pub-XXXXXXXXXXXXXXXX~YYYYYYYYYY \
     --dart-define=ADMOB_BANNER_ID=ca-app-pub-XXXXXXXXXXXXXXXX/1111111111 \
     --dart-define=ADMOB_INTERSTITIAL_ID=ca-app-pub-XXXXXXXXXXXXXXXX/2222222222 \
     --dart-define=ADMOB_APP_OPEN_ID=ca-app-pub-XXXXXXXXXXXXXXXX/3333333333 \
     --dart-define=ADMOB_REWARDED_ID=ca-app-pub-XXXXXXXXXXXXXXXX/4444444444
   ```
   The App ID and the unit IDs must belong to the same AdMob app.
3. To test a release build on your own phone without risking invalid clicks, add the
   device as a **test device** in AdMob (Settings → Test devices).
4. Publish an `app-ads.txt` file on the developer website listed in Play Console.
5. In AdMob → Privacy & messaging, create a **GDPR** message, and a **US state
   regulations** message if you need it. The app shows it through Google's User
   Messaging Platform before any ad request.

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
