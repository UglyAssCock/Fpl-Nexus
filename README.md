# Fantasy Football League (FPL)

An independent Android companion app for fantasy football managers, built with
Flutter. It reads the live Fantasy Premier League game data and, if you sign in on
the official Premier League page, lets you manage your own team.

> This is an independent third-party application and is not affiliated with, endorsed by, or associated with the Premier League or Fantasy Premier League.

| Home | My Team | Live | Difficulty | Player |
|---|---|---|---|---|
| ![](docs/screenshots/02_home.png) | ![](docs/screenshots/04_my_team.png) | ![](docs/screenshots/09_live.png) | ![](docs/screenshots/08_difficulty.png) | ![](docs/screenshots/06_player_profile.png) |

More screenshots are in [`docs/screenshots`](docs/screenshots).

## Documentation

| Topic | File |
|---|---|
| Feature list | [docs/FEATURES.md](docs/FEATURES.md) |
| Build, signing and configuration | [docs/BUILD.md](docs/BUILD.md) |
| AdMob setup | [docs/ADMOB.md](docs/ADMOB.md) |
| FPL API used by the app | [docs/API.md](docs/API.md) |
| Architecture | [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) |
| Known limitations | [docs/LIMITATIONS.md](docs/LIMITATIONS.md) |
| Publishing on Google Play | [docs/PUBLISHING.md](docs/PUBLISHING.md) |
| What you still need to provide | [docs/TODO_FROM_OWNER.md](docs/TODO_FROM_OWNER.md) |

## Quick start

```bash
flutter pub get
flutter test                      # 132 unit + widget tests
flutter run                       # debug build on a device / emulator
flutter build apk --release       # see docs/BUILD.md for signing
flutter build appbundle --release
```

Requirements: Flutter 3.50+ (Dart 3.14+), Android SDK with platform 37, JDK 21+.

## Highlights

* **Real data only.** Everything comes from the public FPL endpoints; nothing is
  mocked in the app. Values the app calculates itself are marked **calc**.
* **Safe sign-in.** You sign in on the official Premier League page inside a web
  view. The app never sees or stores your password; only the session token is kept,
  encrypted by the Android Keystore. A read-only Manager ID mode needs no sign-in.
* **Honest writes.** Transfers, line-up changes and chips are sent to FPL and only
  reported as done after the app re-reads your team and sees the change.
* **Up to 30 teams.** Save teams by Manager ID or sign-in and switch in one tap;
  each signed-in team has its own encrypted session.
* **Official visuals.** Club badges, current kits and player photos from the
  official FPL image servers, cached, with drawn fallbacks.
* **Offline first.** Responses are cached; when the network fails, cached data is
  shown with a freshness badge.
* **Pop design:** blue bands, lime stickers, ink outlines and hard shadows, with
  System / Light / Dark modes and seven accent colours, applied instantly.
* **Drag-and-drop line-ups** and a **15-player transfers pitch**.
* **Leagues & cups:** favourites, monthly standings (one or several months), new
  entries, rank movement between any two gameweeks, an animated league race,
  head-to-head comparison of rivals and of your cup opponent.
* **Match centre:** facts and events, line-ups with substitutes, match statistics,
  head-to-head this season, form guide and season comparison.
* **Gameweek summary** for every week, with chips played and the official Team of
  the Week and Team of the Season.
* **Market & news:** price-change outlook (five levels), recent price changes,
  your purchase / selling prices, injury news by club, newly added players,
  set-piece takers, the 100 most valuable teams and the 100 best leagues.
* **Deadline reminders** 24 h and 2 h before, plus your own custom times.
* **Ads that respect the user:** banner, interstitial, app-open and rewarded formats
  with consent (UMP), frequency caps, and no full-screen ads during onboarding,
  sign-in, transfers or live tracking. Google test IDs are used until you configure
  your own.
