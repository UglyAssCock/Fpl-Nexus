import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../core/cache/cache_store.dart';
import '../../core/config/app_config.dart';
import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/json.dart';
import '../models/bootstrap.dart';
import '../models/element_summary.dart';
import '../models/entry.dart';
import '../models/fixture.dart';
import '../models/history.dart';
import '../models/league.dart';
import '../models/live.dart';
import '../models/my_team.dart';
import '../models/picks.dart';

/// Result wrapper that tells the UI how fresh the data is.
class Fetched<T> {
  const Fetched(this.data, this.fetchedAt, {this.offline = false});
  final T data;
  final DateTime fetchedAt;

  /// True when the network failed and cached data was served instead.
  final bool offline;

  Duration get age => DateTime.now().difference(fetchedAt);
}

/// Cache lifetimes per resource.
class CachePolicy {
  CachePolicy._();
  static const bootstrap = Duration(minutes: 10);
  static const fixtures = Duration(minutes: 10);
  static const fixturesLive = Duration(minutes: 1);
  static const elementSummary = Duration(minutes: 30);
  static const live = Duration(seconds: 60);
  static const entry = Duration(minutes: 5);
  static const history = Duration(minutes: 10);
  static const picksFinished = Duration(hours: 12);
  static const picksCurrent = Duration(minutes: 5);
  static const standings = Duration(minutes: 5);
  static const transfers = Duration(minutes: 10);
  static const eventStatus = Duration(minutes: 2);
  static const myTeam = Duration(seconds: 30);
}

/// Single entry point to FPL data. Implements stale-while-error caching:
/// fresh cache → served directly; otherwise network; on network failure the
/// last cached copy is served with `offline: true`.
class FplRepository {
  FplRepository(this._api, this._cache, {this.ttlScale = 1});

  /// Multiplies every cache lifetime. Data saver uses a larger value so
  /// cached responses are reused for longer.
  final int ttlScale;

  final ApiClient _api;
  final CacheStore _cache;

  ApiClient get api => _api;
  CacheStore get cache => _cache;

  // ---------------------------------------------------------------- core

  Future<Fetched<T>> _get<T>(
    String path, {
    required Duration ttl,
    required T Function(Object? json) parse,
    Map<String, dynamic>? query,
    bool force = false,
    bool auth = false,
    bool parseInBackground = false,
    String? cacheKey,
  }) async {
    final key = cacheKey ??
        (query == null || query.isEmpty
            ? path
            : '$path?${Uri(queryParameters: query.map((k, v) => MapEntry(k, '$v'))).query}');
    final cached = await _cache.read(key);
    if (!force && cached != null && cached.age < ttl * ttlScale) {
      try {
        return Fetched(await _parse(cached.body, parse, parseInBackground),
            cached.fetchedAt);
      } catch (_) {
        await _cache.remove(key);
      }
    }
    try {
      final raw = await _api.getRaw(path, query: query, auth: auth);
      final data = await _parse(raw, parse, parseInBackground);
      final now = DateTime.now();
      await _cache.write(key, raw, at: now);
      return Fetched(data, now);
    } catch (e) {
      final err = ApiException.from(e);
      // Do not mask auth errors or "not found" with stale data.
      if (cached != null && !err.isAuthError && err.kind != ApiErrorKind.notFound) {
        try {
          return Fetched(await _parse(cached.body, parse, parseInBackground),
              cached.fetchedAt,
              offline: true);
        } catch (_) {}
      }
      throw err;
    }
  }

  static Future<T> _parse<T>(
      String raw, T Function(Object?) parse, bool background) async {
    if (background) {
      return compute(_parseIsolate<T>, (raw, parse));
    }
    return parse(await ApiClient.decodeJson(raw));
  }

  static T _parseIsolate<T>((String, T Function(Object?)) args) =>
      args.$2(jsonDecode(args.$1));

  // -------------------------------------------------------------- public

  Future<Fetched<Bootstrap>> bootstrap({bool force = false}) => _get(
        FplEndpoints.bootstrap,
        ttl: CachePolicy.bootstrap,
        force: force,
        parseInBackground: true,
        parse: (j) => Bootstrap.fromJson(asMap(j)),
      );

  Future<Fetched<List<Fixture>>> fixtures(
          {bool force = false, bool live = false}) =>
      _get(
        FplEndpoints.fixtures,
        ttl: live ? CachePolicy.fixturesLive : CachePolicy.fixtures,
        force: force,
        parseInBackground: true,
        parse: (j) => (j is List ? j : const [])
            .whereType<Map>()
            .map((e) => Fixture.fromJson(e.cast<String, dynamic>()))
            .toList(),
      );

  Future<Fetched<ElementSummary>> elementSummary(int id, {bool force = false}) =>
      _get(
        FplEndpoints.elementSummary(id),
        ttl: CachePolicy.elementSummary,
        force: force,
        parse: (j) => ElementSummary.fromJson(asMap(j)),
      );

  Future<Fetched<LiveEvent>> live(int gw, {bool force = false}) => _get(
        FplEndpoints.eventLive(gw),
        ttl: CachePolicy.live,
        force: force,
        parseInBackground: true,
        parse: (j) => LiveEvent.fromJson(asMap(j), gw),
      );

  Future<Fetched<Entry>> entry(int id, {bool force = false}) => _get(
        FplEndpoints.entry(id),
        ttl: CachePolicy.entry,
        force: force,
        parse: (j) => Entry.fromJson(asMap(j)),
      );

  Future<Fetched<EntryHistory>> history(int id, {bool force = false}) => _get(
        FplEndpoints.entryHistory(id),
        ttl: CachePolicy.history,
        force: force,
        parse: (j) => EntryHistory.fromJson(asMap(j)),
      );

  Future<Fetched<List<TransferRecord>>> transferHistory(int id,
          {bool force = false}) =>
      _get(
        FplEndpoints.entryTransfers(id),
        ttl: CachePolicy.transfers,
        force: force,
        parse: (j) => mapList(j, TransferRecord.fromJson),
      );

  Future<Fetched<GwPicks>> picks(int id, int gw,
          {bool finished = false, bool force = false}) =>
      _get(
        FplEndpoints.entryPicks(id, gw),
        ttl: finished ? CachePolicy.picksFinished : CachePolicy.picksCurrent,
        force: force,
        parse: (j) => GwPicks.fromJson(asMap(j), gw),
      );

  /// Classic standings. [phase] 1 = overall; other ids are monthly phases
  /// from bootstrap `phases`.
  Future<Fetched<StandingsPage>> classicStandings(int leagueId,
          {int page = 1, int phase = 1, int newEntriesPage = 1, bool force = false}) =>
      _get(
        FplEndpoints.classicStandings(leagueId),
        query: {
          'page_standings': page,
          if (phase != 1) 'phase': phase,
          if (newEntriesPage != 1) 'page_new_entries': newEntriesPage,
        },
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => StandingsPage.fromJson(asMap(j)),
      );

  Future<Fetched<StandingsPage>> h2hStandings(int leagueId,
          {int page = 1, bool force = false}) =>
      _get(
        FplEndpoints.h2hStandings(leagueId),
        query: {'page_standings': page},
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => StandingsPage.fromJson(asMap(j)),
      );

  Future<Fetched<H2hMatchesPage>> h2hMatches(int leagueId,
          {required int event, int page = 1, bool force = false}) =>
      _get(
        FplEndpoints.h2hMatches(leagueId),
        query: {'event': event, 'page': page},
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => H2hMatchesPage.fromJson(asMap(j)),
      );

  /// Every cup match of [entry] in the cup attached to a league.
  Future<Fetched<H2hMatchesPage>> cupMatches(int cupLeagueId, int entry,
          {bool force = false}) =>
      _get(
        FplEndpoints.h2hMatches(cupLeagueId),
        query: {'page': 1, 'entry': entry},
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => H2hMatchesPage.fromJson(asMap(j)),
      );

  /// Official Team of the Week ([gw]) or Team of the Season (null).
  Future<Fetched<DreamTeam>> dreamTeam(int? gw, {bool force = false}) => _get(
        gw == null ? FplEndpoints.dreamTeamSeason : FplEndpoints.dreamTeam(gw),
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => DreamTeam.fromJson(asMap(j)),
      );

  /// Top 100 most valuable squads (team value + bank).
  Future<Fetched<List<ValuableTeam>>> mostValuableTeams({bool force = false}) =>
      _get(
        FplEndpoints.mostValuableTeams,
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => mapList(j, ValuableTeam.fromJson),
      );

  /// Top 100 private classic leagues by average score.
  Future<Fetched<List<BestLeague>>> bestLeagues({bool force = false}) => _get(
        FplEndpoints.bestLeagues,
        ttl: CachePolicy.standings,
        force: force,
        parse: (j) => mapList(j, BestLeague.fromJson),
      );

  /// Whether bonus points have been added / leagues updated.
  Future<Fetched<Json>> eventStatus({bool force = false}) => _get(
        FplEndpoints.eventStatus,
        ttl: CachePolicy.eventStatus,
        force: force,
        parse: (j) => asMap(j),
      );

  // ------------------------------------------------------- authenticated

  Future<MeInfo> me() async =>
      MeInfo.fromJson(asMap(await _api.getJson(FplEndpoints.me, auth: true)));

  Future<Fetched<MyTeam>> myTeam(int entryId, {bool force = false}) => _get(
        FplEndpoints.myTeam(entryId),
        ttl: CachePolicy.myTeam,
        auth: true,
        force: force,
        cacheKey: 'auth:${FplEndpoints.myTeam(entryId)}',
        parse: (j) => MyTeam.fromJson(asMap(j)),
      );

  /// Transfers already made for the upcoming gameweek (authenticated).
  Future<List<TransferRecord>> latestTransfers(int entryId) async {
    final j = await _api.getJson(FplEndpoints.transfersLatest(entryId),
        auth: true);
    return mapList(j, TransferRecord.fromJson);
  }

  /// Submit transfers. Body mirrors the official web client.
  /// Throws [ApiException] with FPL's reason if rejected.
  Future<Object?> submitTransfers({
    required int entryId,
    required int event,
    required List<({int inId, int outId, int purchasePrice, int sellingPrice})>
        transfers,
    String? chip,
  }) =>
      _api.postJson(FplEndpoints.transfers, {
        'confirmed': true,
        'entry': entryId,
        'event': event,
        'chip': chip,
        'transfers': [
          for (final t in transfers)
            {
              'element_in': t.inId,
              'element_out': t.outId,
              'purchase_price': t.purchasePrice,
              'selling_price': t.sellingPrice,
            }
        ],
      });

  /// Save line-up, captaincy and (optionally) activate a non-transfer chip.
  Future<Object?> saveTeam({
    required int entryId,
    required List<Pick> picks,
    String? chip,
  }) =>
      _api.postJson(FplEndpoints.myTeam(entryId), {
        'chip': chip,
        'picks': [
          for (final p in picks)
            {
              'element': p.element,
              'position': p.position,
              'is_captain': p.isCaptain,
              'is_vice_captain': p.isViceCaptain,
            }
        ],
      });

  Future<void> clearCache() => _cache.clear();

  Future<void> clearAuthCache(int entryId) =>
      _cache.remove('auth:${FplEndpoints.myTeam(entryId)}');
}
