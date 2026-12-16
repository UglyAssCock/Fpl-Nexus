# Features

**Official** means the value is shown exactly as FPL returns it. Values marked
**calc** are derived by the app from official data and are never presented as
official FPL statistics.

## Design
* Bold "pop" look: brand-colour bands, neon highlight stickers, thick ink outlines,
  hard offset shadows and heavy uppercase display type (Archivo / Archivo Black,
  bundled under the SIL Open Font License).
* Electric blue + lime is the default palette; every accent colour gets its own
  matching highlight. Light and dark modes are both supported.

## Navigation
* Bottom navigation: **Home · My Team · Transfers · Leagues · Fixtures · More**.
  The selected tab sits in a highlighted square.
* The **player database** opens from the search icon on Home and from More.
* **More** gives access to Accounts, Chips, Player database, Premier League table,
  Live Gameweek, Statistics, History and Settings.
* **Exit confirmation**: pressing back on Home asks "هل تريد الخروج من التطبيق؟",
  with the buttons إلغاء and خروج. Back on another tab returns to Home, and back
  inside a nested page closes that page. You can turn this off in Settings, and the
  choice is saved.

## Onboarding
Six pages: Welcome, Dashboard, Team & Transfers, Analyse, Live and Connect. They have
Skip, Next, Back and Get Started buttons and page indicators. Onboarding is shown once
and can be replayed from Settings. No ads are shown while it is open.

## Home dashboard
* Manager avatar (initials), team name and the next deadline with a live countdown.
* Header with your initials, name, team, a rank tier tag derived from your official
  overall rank (for example "Elite manager" inside the top 10K) and your favourite
  club's badge. Search opens the player database.
* Deadline card with a live countdown and **Manage team**, followed by a tape strip
  of shortcuts (deadline, squad, transfers, chips, live, points).
* Overall rank with the latest rank movement, GW points (with the global average),
  GW rank and total points.
* Team value, money in the bank and free transfers (free transfers need sign-in,
  because FPL only exposes them to the owner).
* Captains & chips: captain and vice-captain cards with player photos, the active
  chip and the chips you still have.
* A points chart (your GW points against the global average) and the latest GW
  result.
* Tap your name to switch between saved teams.
* Quick access to Transfers, the Premier League table, Chips, Points (live),
  Leagues and Statistics.
* A gameweek overview (average, highest score, transfers made, most captained, most selected)
  that also works without an account.

## My Team
* Pitch view with each club's current kit (drawn shirts offline), names, GW points and prices, and a
  list view.
* C/V markers, injury flags and bench order.
* **Drag and drop:** long-press any player (for example on the bench) and drag them
  onto another; valid targets light up while dragging and formation rules are
  enforced. Tap-to-substitute still works too.
* Rearranging works without signing in (for planning). Saving needs sign-in: change
  captain and vice-captain, then **Save line-up**. The change is sent to FPL and
  confirmed by re-reading your team.
* **Pick Team | Points** tabs. *Points* shows any past gameweek (arrows or tap the
  title to jump): your team on the pitch with each player's points (captain
  multiplied), points, average, highest, GW rank, transfers and hits, bench points,
  chip played and automatic substitutions.
* Tap a player in *Points* (or in another manager's team, or in Live) to see how they
  scored that gameweek: the official per-fixture breakdown (minutes, goals, assists,
  clean sheet, bonus, defensive contribution…), BPS, xG and xA, captaincy and
  auto-sub notes, and a **Player profile** button.

## Player profile
* Official stats: total points, price, ownership, form, points per game, minutes,
  starts, goals, assists, clean sheets, xG, xA, xGI, bonus, BPS, ICT and defensive
  contributions.
* Calculated metrics (marked **calc**): points per £1m, points per 90, xGI per 90,
  G+A vs xGI and minutes per start.
* Player photo and club badge in the header.
* **Tap any stat** to see where the player ranks among everyone in the same
  position, with the top 10 (each opens its own profile).
* **Performance explorer:** choose a metric (points, minutes, BPS, xG, xA, xGI,
  ICT, defensive contributions, price, owners, net transfers) and a range (last 5,
  last 10, season). Shows total, average and best, with an average line. Tap a bar
  for that gameweek's full official breakdown.
* **Upcoming fixtures:** tap one for an opponent preview: league position, points,
  goals and form (calc), and their top FPL players.
* Recent performances table (tap a row for the breakdown) and past seasons.

## Premier League table
In **Fixtures → Table**, **More** and the Home shortcuts. Overall, home and away
views; Champions League and relegation zones; a dot for clubs playing now; and a
tap-to-expand panel per club with goals, clean sheets, the latest five results,
the next five fixtures with difficulty and the club's top FPL scorers. Calculated
from official results and marked **calc**.

## Accounts (up to 30 teams)
* Save up to 30 FPL teams, by Manager ID (read-only) and/or by signing in on the
  official page (full access). Each signed-in team keeps its own encrypted session
  token; passwords are never seen or stored.
* Switch in one tap from Home (tap your name) or More (tap the account card).
* **More → Accounts:** see every saved team with its status, make one active, sign
  in or out per team, remove a team, and drag to reorder.
* Signing in to add a team always starts from a clean web session, so a different
  Premier League account can be used each time.

## Images
Club badges, current-season kits and player photos come from the official FPL
image servers, chosen by the IDs the FPL API returns, so they follow the season
the game is in. They are cached on the device. **Settings → Official images**
turns them off; drawn badges and shirts in club colours are used then, and when
offline.

## Players database
Search that ignores case and accents, and filters for position, club, price range,
availability and minimum minutes. More than 15 sort options are available, with
calculated ones marked. Long-press players to compare them.

## Player comparison
Up to 3 players side by side, or 5 with an optional rewarded unlock. Includes a
radar chart of normalised metrics, a head-to-head table, upcoming fixtures and a
recent-points chart.

## Transfers
* Your **full 15-player squad on a pitch** (2 GK, 5 DEF, 5 MID, 3 FWD) with prices
  (selling prices when signed in) and next opponents coloured by difficulty.
* Tap a player to **replace** them, **remove** them (leaving an empty "+" slot to
  fill later, with the money added to the bank), undo a transfer, or open their
  profile. Replacements are searched, filtered and sorted with the position locked;
  players who would break the club limit or your budget are flagged.
* A summary bar with free transfers, points cost and bank, updated live. Incoming
  players are marked **IN**.
* Full validation: squad size, position counts, max 3 per club, budget, duplicates
  and unavailable players.
* Wildcard and Free Hit can be played with the transfers when they are available.
* **Execution (signed in):** a confirmation sheet, then the request is sent to FPL.
  The app re-reads your team and only says "confirmed" when the new players are
  there. If FPL rejects the request, its exact message is shown and the app states
  that nothing was changed.
* **Planner mode (not signed in):** you can plan with official prices, and assumed
  values are clearly labelled.

## Fixtures
* All fixtures grouped by gameweek, with scores and live state. Tap any match to
  open the **match centre**:
  * **Facts:** kick-off, gameweek, difficulty, minutes; events (goals, assists, own
    goals, penalties, cards, saves, bonus) and the top 5 in the bonus points system.
  * **Line-ups:** starting XI and substitutes used for both clubs, with minutes and
    FPL points (from the live feed). Before kick-off: official team news.
  * **Stats:** match statistics (goals, xG, xA, defensive contributions, saves,
    cards, bonus, BPS), head to head and recent meetings this season, the form
    guide (last 5) and a this-season comparison (position, points, W-D-L, goals,
    clean sheets, home / away form).
* A fixture-difficulty matrix over 3, 6 or 8 gameweeks, sorted by easiest run, with
  blank and double gameweeks marked.
* Per-club fixtures and results.

## Live gameweek
* Provisional points per player from the official live feed, each player's playing
  status, and the captain multiplier with vice-captain fallback.
* Projected bonus from live BPS (calc), using FPL's tie rules, until the official
  bonus is added.
* Estimated auto-subs (calc) until FPL processes the real ones.
* Top performers and all matches.
* Auto-refresh only while matches are in play, at an interval you choose.
* Live rank estimates are **not** shown, because they cannot be computed reliably
  from public data.

## Leagues
* **Leagues** and **Cups** tabs. Star any league or cup to pin it under Favourites.
* Monthly standings: pick one month (official FPL phase standings) or several
  months (added up from each manager's gameweek scores, calc).
* New entries (managers who joined and are not ranked yet).
* Each manager's previous rank ("was 11"), and a **Movement** tab showing league
  rank at any gameweek against any later one (e.g. GW1 19th → GW15 2nd).
* **Race**: an animated bar-chart race of cumulative points, gameweek by gameweek.
* **Compare**: select managers in the standings to compare them side by side
  (points, ranks, captain, chips, value, transfers, hits, bench points, best week,
  charts, shared players and differentials). Two at a time for free; a rewarded ad
  unlocks up to six for 24 hours.
* **Cups**: the FPL Cup and every league cup, each tie with round, score and winner,
  and a one-tap comparison against your opponent.
* Your classic and head-to-head leagues with rank and rank change.
* Paginated standings with infinite scroll, H2H matches by gameweek, and local
  filtering by name.
* Open any league by ID or pasted URL (FPL has no public league-name search).
* Manager profiles: season summary, history chart, and their team and points for
  any gameweek (tap a player for that gameweek's breakdown).

## Gameweek summary
Any finished or current gameweek: highest points (tap for that team), average,
transfers made, most selected, most captained, most vice-captained, most transferred
in, top scorer, and the number of Wildcards, Bench Boosts, Free Hits and Triple
Captains played. The official **Team of the Week** with its total points and player
of the week, and the **Team of the Season** with the player of the season.

## Market & news
* **Price changes:** FPL's own projection for every player in five levels (very
  likely to drop, likely to drop, unlikely to change, likely to rise, very likely to
  rise), progress to the next change, ownership and net transfers; recent price
  changes (change, previous and new price) this gameweek and this season; and, for
  your squad, purchase and selling prices (signed in). Filters: all players or my
  team, position and club.
* **Injury news:** latest news, and every club with its number of flagged players;
  tap a club for each player's injury type, report date, expected return and chance
  of playing.
* **Newly added players**, **set-piece takers** (penalties, free kicks, corners),
  **most valuable teams** (top 100) and **best leagues** (top 100).

## History
Your current season gameweek by gameweek (points, rank, bank, value, transfers,
hits, bench points), a rank progression chart, best and worst gameweeks, chips used,
the full transfer history, and past seasons.

## Chips
The status of every chip: available, active, played (with gameweek) or unavailable.
When signed in, the official status from FPL is used. Bench Boost and Triple Captain
can be activated with a confirmation that is verified afterwards. Wildcard and Free
Hit are played from Transfers.

## Statistics
* Leaders: top scorers and the best player per position.
* Value & form: points per million (calc), form and points per 90.
* Transfers: most transferred in and out this GW, and most owned.
* Teams: a table computed from finished fixtures (calc), with goals for and against.
* Insights (optional rewarded unlock): differentials, xGI over- and
  under-performers, and value efficiency.

## Settings
* Theme: System Default (تلقائي حسب النظام), Light (فاتح) or Dark (داكن).
* Accent colour: FPL Green, Emerald, Blue (default), Purple, Orange, Red or Teal, each
  with a matching highlight colour. The choice is saved and applied instantly.
* Notifications: deadline reminders 24 h and 2 h before (each can be turned off)
  plus up to five custom times (1–72 h before), kickoff alerts (with an
  option for your favourite club only) and a gameweek wrap-up. Permission is
  requested when you turn one on.
* Refresh: refresh on launch, auto-refresh live scores at an interval you choose, and
  data saver.
* Clear cache (shows its size, also clears cached images), accounts, log out and
  remove the active team.
* Official images on/off.
* Exit confirmation toggle, replay the introduction, ad privacy choices (when consent
  applies).
* "تقييم التطبيق · Rate the app" opens the Play Store listing, falling back to the web
  page.
* About, privacy policy, terms, open-source licences and version.

## Offline and errors
Every screen has skeleton, empty and error states with retry. Cached data is used
when offline, with an "Offline · updated X ago" badge. The app also detects FPL's
"game is being updated" maintenance window and rate limiting, which it retries with
back-off.
