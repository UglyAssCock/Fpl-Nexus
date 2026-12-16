# FPL API reference (as used by Fantasy Football League (FPL))

FPL has no officially documented API. These are the endpoints the official web game
uses, which were verified live while building the app. Every path is defined once,
in `lib/core/config/app_config.dart` (`FplEndpoints`); if FPL changes something, that
is the only place to edit.

Base URL: `https://fantasy.premierleague.com/api`

## Public endpoints (no sign-in)

| Endpoint | Used for | Cache TTL* |
|---|---|---|
| `GET /bootstrap-static/` | Gameweeks (deadlines, averages, most captained…), 20 clubs, ~680 players with season stats, positions, chips, game rules (`game_settings`: squad size, club limit, transfer cost), total managers | 10 min |
| `GET /fixtures/` | All 380 fixtures: kickoff, scores, difficulty (`team_h_difficulty` / `team_a_difficulty`), live state, per-match stats (goals, assists, cards, bonus, `bps`) | 10 min (1 min while a GW is live) |
| `GET /element-summary/{player}/` | Player upcoming fixtures, GW-by-GW history, past seasons | 30 min |
| `GET /event/{gw}/live/` | Live points and stats per player; `explain` blocks per fixture | 1 min |
| `GET /entry/{manager}/` | Manager profile: name, team, overall/GW rank and points, value, bank, classic and H2H leagues with ranks | 5 min |
| `GET /entry/{manager}/history/` | Current-season GW history, past seasons, chips played | 10 min |
| `GET /entry/{manager}/event/{gw}/picks/` | Squad for a gameweek: picks, captaincy, active chip, automatic subs, GW summary | 5 min (12 h for finished GWs) |
| `GET /entry/{manager}/transfers/` | Every transfer this season | 10 min |
| `GET /leagues-classic/{id}/standings/?page_standings=N` | Classic standings (50 per page, `has_next`) | 5 min |
| `GET /leagues-h2h/{id}/standings/` | H2H standings | 5 min |
| `GET /leagues-h2h-matches/league/{id}/?event=&page=` | H2H matches | 5 min |

\*The TTL is how long a cached response is reused before a refetch. Pull-to-refresh
skips it, and data saver multiplies it by 3. Cached data is always kept as a fallback
for offline use.

## Authenticated endpoints (signed in)

All of these send the header `X-Api-Authorization: Bearer <access_token>`.

| Endpoint | Used for |
|---|---|
| `GET /me/` | Which manager ID belongs to the signed-in account |
| `GET /my-team/{manager}/` | Upcoming squad with **selling/purchase prices**, official chip status, and transfer state (free transfers, bank, value, cost) |
| `POST /my-team/{manager}/` | Save line-up and captaincy, or activate Bench Boost / Triple Captain. Body: `{"chip": null\|"bboost"\|"3xc", "picks": [{"element", "position", "is_captain", "is_vice_captain"}]}` |
| `POST /transfers/` | Make transfers (and play Wildcard / Free Hit). Body: `{"confirmed": true, "entry", "event", "chip": null\|"wildcard"\|"freehit", "transfers": [{"element_in", "element_out", "purchase_price", "selling_price"}]}` |

The POST body formats follow what the official web client sends. Because FPL does
not document them, the app never assumes success: after every POST it re-reads
`/my-team/` and reports success only when the change is visible. Any error FPL
returns (for example `non_field_errors`) is shown verbatim, and the app states that
nothing was changed.

## Authentication

The game signs in through the Premier League account service, which uses OpenID
Connect:

* Authority: `https://account.premierleague.com/as`
* Token endpoint: `https://account.premierleague.com/as/token`
* Public web client: `bfcbaf69-aade-4c1b-8f00-c1cb8a193030` (override with
  `--dart-define=PL_OIDC_CLIENT_ID=` if it changes)

How Fantasy Football League (FPL) signs in:
1. The official sign-in page is opened in a web view. Navigation is restricted to
   `*.premierleague.com` over HTTPS.
2. The user signs in **on that official page**. The app does not read form fields
   and does not inject anything into the login domain.
3. Back on `fantasy.premierleague.com`, the official web client stores its OIDC
   session in browser storage (`oidc.user:<authority>:<client_id>`). The app reads
   only `access_token`, `refresh_token` and `expires_at` from it.
4. The tokens go to Android Keystore-backed secure storage. `/me/` confirms the
   manager ID.
5. Access tokens are refreshed shortly before they expire with a
   `grant_type=refresh_token` form POST. The refresh token rotates. A rejected refresh
   signs the user out cleanly.
6. Log out deletes the tokens and clears the web view's cookies and storage.

## Error handling
`ApiException` maps errors into kinds:

| Kind | Cause | Retried? |
|---|---|---|
| offline | No connection | Yes, with back-off |
| timeout | Request timed out | Yes, with back-off |
| rateLimited | HTTP 429 | Yes, honouring `Retry-After` |
| server | HTTP 5xx | Yes, with back-off |
| gameUpdating | FPL's "The game is being updated" page | Yes, with back-off |
| unauthorized | HTTP 401 | Refreshes the token and retries **once** |
| forbidden | HTTP 403 | No |
| notFound | HTTP 404 | No |
| rejected | HTTP 400 with FPL's message | No |

POST requests are never retried automatically, so a transfer cannot be submitted
twice. HTML responses are never cached as data.
