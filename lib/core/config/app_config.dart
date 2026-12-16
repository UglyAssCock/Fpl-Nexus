/// Central, compile-time application configuration.
///
/// Values that differ between development and production (ad unit IDs,
/// store listing) can be overridden at build time with `--dart-define`, so no
/// secret or production identifier needs to be committed to source control.
class AppConfig {
  AppConfig._();

  static const String appName = 'Fantasy Football League (FPL)';

  /// Short form for tight spaces (stickers, tooltips).
  static const String shortName = 'FFL';
  static const String tagline = 'Your fantasy football command centre';

  /// Android application ID. Must match `applicationId` in
  /// android/app/build.gradle.kts.
  static const String packageName = String.fromEnvironment(
    'APP_PACKAGE_NAME',
    defaultValue: 'com.nexusxi.fantasy',
  );

  /// Play Store listing. Falls back to the package-name based URL.
  static const String playStoreUrlOverride =
      String.fromEnvironment('PLAY_STORE_URL');

  static String get playStoreWebUrl => playStoreUrlOverride.isNotEmpty
      ? playStoreUrlOverride
      : 'https://play.google.com/store/apps/details?id=$packageName';

  static String get playStoreMarketUrl => 'market://details?id=$packageName';

  static const String privacyPolicyUrl = String.fromEnvironment(
    'PRIVACY_POLICY_URL',
    defaultValue: '',
  );

  static const String supportEmail = String.fromEnvironment(
    'SUPPORT_EMAIL',
    defaultValue: '',
  );

  /// Whether club badges, kits and player photos from the official FPL image
  /// servers are shown by default (users can change it in Settings). Build
  /// with `--dart-define=OFFICIAL_IMAGES=false` to ship with them off.
  static const bool officialImagesDefault =
      bool.fromEnvironment('OFFICIAL_IMAGES', defaultValue: true);

  static const String disclaimer =
      'This is an independent third-party application and is not affiliated '
      'with, endorsed by, or associated with the Premier League or Fantasy '
      'Premier League.';
}

/// FPL web/API locations. Kept in one place so a change on FPL's side only
/// needs one edit.
class FplEndpoints {
  FplEndpoints._();

  static const String siteBase = 'https://fantasy.premierleague.com';
  static const String apiBase = '$siteBase/api';

  // Public endpoints
  static const String bootstrap = '/bootstrap-static/';
  static const String fixtures = '/fixtures/';
  static String elementSummary(int id) => '/element-summary/$id/';
  static String eventLive(int gw) => '/event/$gw/live/';
  static const String eventStatus = '/event-status/';
  static String dreamTeam(int gw) => '/dream-team/$gw/';
  static const String dreamTeamSeason = '/dream-team/';
  static const String mostValuableTeams = '/stats/most-valuable-teams/';
  static const String bestLeagues = '/stats/best-classic-private-leagues/';
  static String entry(int id) => '/entry/$id/';
  static String entryHistory(int id) => '/entry/$id/history/';
  static String entryTransfers(int id) => '/entry/$id/transfers/';
  static String entryPicks(int id, int gw) => '/entry/$id/event/$gw/picks/';
  static String classicStandings(int id) => '/leagues-classic/$id/standings/';
  static String h2hStandings(int id) => '/leagues-h2h/$id/standings/';
  static String h2hMatches(int id) => '/leagues-h2h-matches/league/$id/';

  // Authenticated endpoints (require X-Api-Authorization bearer token)
  static const String me = '/me/';
  static String myTeam(int id) => '/my-team/$id/';
  static String transfersLatest(int id) => '/entry/$id/transfers-latest/';
  static const String transfers = '/transfers/';
}

/// Premier League account (OpenID Connect) details used by the official FPL
/// web client. Login itself always happens on the official page inside a
/// web view: the app never sees the user's password.
class PlAuthConfig {
  PlAuthConfig._();

  static const String authority = 'https://account.premierleague.com/as';
  static const String tokenEndpoint = '$authority/token';
  static const String clientId = String.fromEnvironment(
    'PL_OIDC_CLIENT_ID',
    defaultValue: 'bfcbaf69-aade-4c1b-8f00-c1cb8a193030',
  );

  /// Page opened in the login web view. The official site handles the
  /// redirect to the Premier League account login.
  static const String loginStartUrl = 'https://fantasy.premierleague.com/';

  /// Hosts the login web view may navigate to.
  static const List<String> allowedLoginHosts = [
    'fantasy.premierleague.com',
    'account.premierleague.com',
    'premierleague.com',
    'www.premierleague.com',
    'users.premierleague.com',
    // Social sign-in providers offered on the official page
    'accounts.google.com',
    'appleid.apple.com',
    'www.facebook.com',
    'm.facebook.com',
  ];
}
