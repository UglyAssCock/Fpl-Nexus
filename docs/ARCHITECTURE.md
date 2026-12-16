# Architecture

```
lib/
  main.dart              bootstrap: Hive, notifications, ProviderScope
  app.dart               MaterialApp.router, theme, app lifecycle (ads)
  router.dart            GoRouter: onboarding redirect, 5-branch shell, pages
  core/
    config/              AppConfig, FplEndpoints, PlAuthConfig, AdConfig
    network/             ApiClient (Dio, retry/back-off, auth header, 401 refresh), ApiException
    cache/               CacheStore (Hive) – raw response bodies + fetch time
    storage/             KeyValueStore (Hive settings), SecretStore (flutter_secure_storage)
    utils/               lenient JSON readers, formatting
  data/
    models/              typed, immutable models for every endpoint
    repositories/        FplRepository – cache-then-network, stale-on-error, writes
  auth/                  AuthService – token storage, refresh, expiry
  domain/                pure logic, unit-tested:
                         transfer_planner, lineup, live_points, bonus,
                         fixture_difficulty, player_query
  state/                 Riverpod providers: core services, settings, session, data
  ads/                   AdManager, banner, protected flows, rewards
  notifications/         NotificationService (local reminders) + sync provider
  ui/                    theme (AppTheme, AppColors, accents), shared widgets
  features/              one folder per screen
```

## Data flow
`Widget → Riverpod provider → FplRepository → (CacheStore | ApiClient → FPL)`

* **Repository pattern.** Screens never touch HTTP. `FplRepository._get` returns
  `Fetched<T>`, which carries the data, the fetch time and an `offline` flag.
  1. A fresh cache entry is returned immediately.
  2. Otherwise the network is used and the raw body is cached.
  3. If the network fails, the stale cache is returned with `offline: true`.
     Auth and not-found errors are never masked this way.
* **Parsing.** Large payloads are decoded on a background isolate (`compute`).
* **Domain logic is pure.** Validation, live scoring and bonus projection have no
  Flutter or IO dependencies, so they are unit-tested against real responses.
* **Session.** `SessionState` has three modes:
  * none: public data only
  * manager: a public Manager ID, read-only
  * signedIn: official tokens, full access

  `mySquadProvider` uses the authenticated `/my-team/` when signed in, and otherwise
  the public picks.
* **Writes** (`submitTransfers`, `saveTeam`) are never retried. After a write the
  app force-refreshes and verifies the change.

## State management
Riverpod 3 (`flutter_riverpod`):
* `Provider`s for services.
* `FutureProvider` (with families) for data.
* `Notifier`s for settings, session and rewards.

Automatic provider retry is disabled, because the network layer already retries
with back-off.

## Persistence
| What | Where |
|---|---|
| Settings, linked Manager ID, reward expiry | Hive box `settings_v1` |
| API responses | Hive box `api_cache_v1` |
| OAuth tokens | `flutter_secure_storage` (Android Keystore / EncryptedSharedPreferences) |

Cloud backup and device transfer are disabled for app data
(`data_extraction_rules.xml`, `allowBackup=false`).

## Theming
`AppTheme.build(brightness, accent)` creates the full Material 3 theme plus an
`AppColors` extension (success, warning, danger, FDR colours, pitch, skeleton).
Foreground colours on accents are chosen by WCAG contrast. Theme changes apply
instantly through `settingsProvider`.

## Navigation
GoRouter with a `StatefulShellRoute.indexedStack`, so each tab keeps its own stack.
Detail pages use the root navigator. A redirect sends users to onboarding until it is
completed. Back handling lives in `AppShell` (`PopScope`):
* inside a nested page, the page pops
* on another tab, the app returns to Home
* on Home, the app asks before exiting, if that setting is on
