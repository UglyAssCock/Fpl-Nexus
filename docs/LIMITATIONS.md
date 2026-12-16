# Known limitations

These are honest limits of what FPL makes possible, not missing work.

1. **The FPL API is undocumented.** Endpoints, fields or sign-in can change without
   notice, usually at the start of a season. All paths are in one config class, and
   the sign-in client id can be overridden at build time. Parsing is lenient (missing
   fields fall back to defaults), but a large change on FPL's side may need an update.
2. **Sign-in depends on the official web flow.** The app captures the session that
   the official FPL web client creates after you sign in on the official page. If
   the Premier League changes its login technology, in-app sign-in may stop working
   until the app is updated. Read-only Manager ID mode keeps working because it only
   uses public endpoints.
3. **Write request formats are unverified.** The bodies for transfers, line-up and
   chips follow the official web client but are not publicly documented. The app
   never reports a write as successful unless it can see the change afterwards; if
   FPL rejects a request, its message is shown verbatim. These writes could not be
   exercised against a real account during development, because that needs your own
   sign-in.
4. **Without sign-in, some values are estimates.** Free transfers, purchase/selling
   prices and official chip status are only visible to the account owner. In
   read-only mode the planner uses current prices and an assumed number of free
   transfers, labelled as such, and chip status is calculated from your history.
5. **No live rank estimates.** A reliable live rank needs data on millions of teams,
   which public endpoints do not provide, so the app does not show one. Live points,
   projected bonus and estimated auto-subs are shown and labelled provisional or
   calc.
6. **No league search by name.** FPL has no public endpoint for this. Leagues are
   opened from your own list or by ID or link, and members can be filtered locally.
7. **Rate limiting.** FPL throttles heavy use (HTTP 429). The app caches, honours
   `Retry-After` and polls live data only while matches are in play.
8. **Maintenance windows.** FPL goes offline while gameweeks are processed ("The game
   is being updated"). The app detects this and shows cached data.
9. **Android only and portrait only,** by design.
10. **Official images need a connection.** Badges, kits and player photos are
    downloaded from the official FPL image servers the first time they are shown,
    then cached. Offline, or with **Settings → Official images** off, drawn badges
    and shirts in club colours are shown instead. A player added very recently can
    have no photo yet; the kit is shown in that case. See PUBLISHING.md about
    image rights before releasing on Google Play.
11. **Notifications are local.** Reminders are scheduled on the device from official
    deadlines and kickoffs (inexact alarms, typically within a few minutes). There
    is no push server, so there are no goal alerts.
12. **Screenshots** in `docs/screenshots` were rendered with sample data. The test
    renderer has no Arabic font, so Arabic labels show as boxes there; on a phone they
    render with the system font.
13. **Premier League table is calculated.** It is built from official FPL match
    results (points, goal difference, goals scored). Points deductions and
    head-to-head tie-breaks are not known to FPL, so in rare cases it can differ
    from the official table; it is marked **calc** in the app.
14. **No native password form, by design.** Sign-in and account creation happen
    inside the app, but on the official Premier League form shown in a secure web
    view: the app opens that form directly and never sees your password. There is
    no public API for signing in or registering with a password, and asking for an
    FPL password in an app-made form would expose it, so the app does not do that.
15. **Head to head covers this season only.** FPL publishes the current season's
    fixtures only, so earlier meetings between clubs cannot be shown. Possession and
    shots are not published by FPL either.
16. **Line-ups are built from the live feed.** Players who featured are shown with
    their minutes; unused substitutes are not published by FPL.
17. **League analysis is limited to the top 50 loaded managers.** Combined months,
    rank movement and the race need one history request per manager, so they use
    the first 50 managers of a league to stay within FPL's rate limits.
18. **Price predictions are FPL's own projections.** They can change during the day
    and FPL can lock prices; they are a guide, not a guarantee.
