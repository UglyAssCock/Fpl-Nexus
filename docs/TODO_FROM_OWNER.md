# What only you can provide

The app is complete and builds without any of these items. It runs with safe
defaults (test ads in debug and testing builds, debug signing) until you provide them.

| # | Item | Why | Where it goes |
|---|---|---|---|
| 1 | **Upload keystore** (`.jks`) + store password, key alias, key password | Sign release builds for Google Play | `android/key.properties` (git-ignored) or `NEXUS_KEYSTORE_*` env vars ([BUILD.md](BUILD.md#signing-your-upload-key)) |
| 2 | ~~AdMob App ID~~ | Done: `ca-app-pub-7333057565331280~8499411191` is the release default | — |
| 3 | ~~AdMob ad unit IDs~~ | Done: all four units are the release defaults; publish `app-ads.txt` ([ADMOB.md](ADMOB.md)) | Your website |
| 4 | **AdMob privacy messages** (GDPR, US states) | Consent form shown by UMP | AdMob console → Privacy & messaging |
| 5 | **Privacy policy URL** | Required by Play and AdMob | Host `docs/privacy-policy.md` (fill in the placeholders), then `--dart-define=PRIVACY_POLICY_URL=…` |
| 6 | **Support email** (optional) | Shown in About / Legal | `--dart-define=SUPPORT_EMAIL=…` |
| 7 | **Final package name** (optional) | Currently `com.nexusxi.fantasy`; it is permanent once published | See [BUILD.md](BUILD.md#changing-the-application-id) |
| 8 | **Play listing URL** (only if the package changes) | "Rate the app" link | `--dart-define=PLAY_STORE_URL=…` |
| 9 | **Real-account test** of sign-in and transfers | These flows need your own Premier League account; nobody else's credentials should be used | Install a build, sign in, and try a captain change first, since it is the easiest to revert |

Nothing here should ever be committed to git.
