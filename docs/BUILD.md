# Building Fantasy Football League (FPL)

## Requirements
* Flutter **3.50+** (Dart 3.14+)
* Android SDK with **platform 37** and build-tools 36 (`compileSdk = 37`,
  `targetSdk = 36`, `minSdk = 24`)
* JDK 21 or newer

```bash
flutter pub get
flutter analyze
flutter test
```

## Debug build
```bash
flutter build apk --debug
# build/app/outputs/flutter-apk/app-debug.apk
```

## Release builds
```bash
flutter build apk --release          # build/app/outputs/flutter-apk/app-release.apk
flutter build appbundle --release    # build/app/outputs/bundle/release/app-release.aab
```

Release builds are minified (R8) and resource-shrunk. **Without a keystore they are
signed with the debug key**, so they install for testing but **cannot be uploaded to
Google Play**. Configure your own key as described below.

## Signing (your upload key)

Signing secrets are never committed. `android/key.properties`, `*.jks` and
`*.keystore` are git-ignored.

### 1. Create a keystore (once)
```bash
keytool -genkeypair -v \
  -keystore ~/keys/nexus-xi-upload.jks \
  -storetype JKS -keyalg RSA -keysize 4096 -validity 10000 \
  -alias upload
```
Keep this file and its passwords safe and backed up. With Play App Signing, Google
holds the app signing key and this is only your **upload** key; it can be reset
through Play Console support if lost.

### 2a. Local builds: `android/key.properties`
```properties
storeFile=/absolute/path/to/nexus-xi-upload.jks
storePassword=YOUR_STORE_PASSWORD
keyAlias=upload
keyPassword=YOUR_KEY_PASSWORD
```

### 2b. CI builds: environment variables
| Variable | Meaning |
|---|---|
| `NEXUS_KEYSTORE_PATH` | path to the `.jks` file |
| `NEXUS_KEYSTORE_PASSWORD` | keystore password |
| `NEXUS_KEY_ALIAS` | key alias (e.g. `upload`) |
| `NEXUS_KEY_PASSWORD` | key password |

`key.properties` takes precedence when both are present. Check the signature with:
```bash
keytool -printcert -jarfile build/app/outputs/flutter-apk/app-release.apk
```

## Build-time configuration

Everything you may need to change is passed at build time, so no code edits are
needed.

### Gradle property / environment variable
| Name | Purpose | Default |
|---|---|---|
| `-PadmobAppId=` or env `ADMOB_APP_ID` | AdMob **App ID** (`ca-app-pub-…~…`) written into the release manifest | `ca-app-pub-7333057565331280~8499411191` (debug builds always use Google's sample app ID) |

### `--dart-define` values
| Name | Purpose | Default |
|---|---|---|
| `ADMOB_BANNER_ID` | Banner ad unit (release only) | this app's production unit ([ADMOB.md](ADMOB.md)) |
| `ADMOB_INTERSTITIAL_ID` | Interstitial ad unit (release only) | this app's production unit ([ADMOB.md](ADMOB.md)) |
| `ADMOB_APP_OPEN_ID` | App-open ad unit (release only) | this app's production unit ([ADMOB.md](ADMOB.md)) |
| `ADMOB_REWARDED_ID` | Rewarded ad unit (release only) | this app's production unit ([ADMOB.md](ADMOB.md)) |
| `ADMOB_TEST_ADS` | `true` makes a release build request Google test units only; use it for every APK installed for testing | `false` |
| `ADS_ENABLED` | `false` disables all ads | `true` |
| `PLAY_STORE_URL` | Store listing URL for "Rate the app" | `https://play.google.com/store/apps/details?id=<package>` |
| `APP_PACKAGE_NAME` | Package used for the store link | `com.nexusxi.fantasy` |
| `PRIVACY_POLICY_URL` | Hosted privacy policy, linked from the in-app policy | none |
| `SUPPORT_EMAIL` | Contact address shown in About/Legal | none |
| `PL_OIDC_CLIENT_ID` | Overrides the Premier League sign-in client id, should it change | current web client id |

The easiest approach is a git-ignored `config/prod.json`:
```json
{
  "PRIVACY_POLICY_URL": "https://example.com/nexus-xi/privacy",
  "SUPPORT_EMAIL": "support@example.com"
}
```
```bash
flutter build appbundle --release \
  --dart-define-from-file=config/prod.json
```
`config/` is already in `.gitignore`.

## Changing the application ID
The id is `com.nexusxi.fantasy`. To change it, edit `namespace` and `applicationId`
in `android/app/build.gradle.kts`, move `MainActivity.kt` to the matching package,
and pass `--dart-define=APP_PACKAGE_NAME=<new id>` so the "Rate the app" link
matches. The id is permanent once the app is published.

## Icons, splash and screenshots
* Launcher icon (adaptive + monochrome) and splash come from
  `assets/branding/*.png`: `dart run flutter_launcher_icons` and
  `dart run flutter_native_splash:create`.
* The notification icon is `android/app/src/main/res/drawable/ic_stat_notify.xml`.
* Screenshots are regenerated with real fonts and sample data by
  `flutter test screenshots_test --update-goldens`, which writes to
  `docs/screenshots/`.

## Tests
`flutter test` runs 90+ unit and widget tests. The `test/fixtures/*.json` files are
real FPL responses, trimmed and with manager names anonymised. The tests cover:
* model parsing, repository caching, offline fallback, errors, retry and auth headers
* token refresh, transfer validation, line-up rules, bonus projection and live
  points (checked against the official GW score)
* player search, fixture difficulty, reminder scheduling and ad frequency policy
* settings persistence, themes and contrast
* onboarding, navigation, exit confirmation and settings
* layouts at 320, 412 and 600 dp widths

## GitHub Actions
`.github/workflows/android.yml` runs on every push. It analyzes and tests the code,
then builds the debug APK, the release APKs (universal and per-ABI) and the AAB.
Download them from **Actions → Android build → (a run) → Artifacts**.

Optional repository secrets (Settings → Secrets and variables → Actions):

| Secret | Content |
|---|---|
| `NEXUS_KEYSTORE_BASE64` | `base64 -w0 upload.jks` output |
| `NEXUS_KEYSTORE_PASSWORD`, `NEXUS_KEY_ALIAS`, `NEXUS_KEY_PASSWORD` | Keystore credentials |
| `ADMOB_APP_ID` | AdMob App ID |
| `NEXUS_PROD_CONFIG_JSON` | Contents of `config/prod.json` (ad unit IDs, URLs) |

Without these secrets, builds are debug-signed and use test ads.
