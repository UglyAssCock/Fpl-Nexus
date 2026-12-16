import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/bootstrap.dart';
import '../data/models/element_summary.dart';
import '../data/models/entry.dart';
import '../data/models/fixture.dart';
import '../data/models/history.dart';
import '../data/models/league.dart';
import '../data/models/live.dart';
import '../data/models/my_team.dart';
import '../data/models/picks.dart';
import '../data/repositories/fpl_repository.dart';
import 'core_providers.dart';
import 'session.dart';

// Each provider reads through the repository's cache. To force a network
// refresh call the matching repository method with `force: true` and then
// `ref.invalidate(...)` (see `refreshers.dart`).

final bootstrapProvider = FutureProvider<Fetched<Bootstrap>>(
    (ref) => ref.watch(repositoryProvider).bootstrap());

final fixturesProvider = FutureProvider<Fetched<List<Fixture>>>((ref) async {
  final live = ref.watch(bootstrapProvider).value?.data.isGameweekLive ?? false;
  return ref.watch(repositoryProvider).fixtures(live: live);
});

final elementSummaryProvider = FutureProvider.autoDispose
    .family<Fetched<ElementSummary>, int>(
        (ref, id) => ref.watch(repositoryProvider).elementSummary(id));

final liveProvider = FutureProvider.autoDispose.family<Fetched<LiveEvent>, int>(
    (ref, gw) => ref.watch(repositoryProvider).live(gw));

final entryProvider = FutureProvider.autoDispose.family<Fetched<Entry>, int>(
    (ref, id) => ref.watch(repositoryProvider).entry(id));

final historyProvider =
    FutureProvider.autoDispose.family<Fetched<EntryHistory>, int>(
        (ref, id) => ref.watch(repositoryProvider).history(id));

final transferHistoryProvider =
    FutureProvider.autoDispose.family<Fetched<List<TransferRecord>>, int>(
        (ref, id) => ref.watch(repositoryProvider).transferHistory(id));

final picksProvider = FutureProvider.autoDispose
    .family<Fetched<GwPicks>, ({int entry, int gw})>((ref, a) async {
  final b = await ref.watch(bootstrapProvider.future);
  final finished = b.data.eventById(a.gw)?.finished ?? false;
  return ref.watch(repositoryProvider).picks(a.entry, a.gw, finished: finished);
});

final classicStandingsProvider = FutureProvider.autoDispose
    .family<Fetched<StandingsPage>, ({int league, int page})>((ref, a) =>
        ref.watch(repositoryProvider).classicStandings(a.league, page: a.page));

/// Classic standings for a monthly phase (phase 1 = overall).
final phaseStandingsProvider = FutureProvider.autoDispose
    .family<Fetched<StandingsPage>, ({int league, int page, int phase})>(
        (ref, a) => ref
            .watch(repositoryProvider)
            .classicStandings(a.league, page: a.page, phase: a.phase));

final cupMatchesProvider = FutureProvider.autoDispose
    .family<Fetched<H2hMatchesPage>, ({int cup, int entry})>((ref, a) =>
        ref.watch(repositoryProvider).cupMatches(a.cup, a.entry));

/// Team of the Week for a gameweek, or Team of the Season when null.
final dreamTeamProvider = FutureProvider.autoDispose
    .family<Fetched<DreamTeam>, int?>(
        (ref, gw) => ref.watch(repositoryProvider).dreamTeam(gw));

final mostValuableTeamsProvider =
    FutureProvider.autoDispose<Fetched<List<ValuableTeam>>>(
        (ref) => ref.watch(repositoryProvider).mostValuableTeams());

final bestLeaguesProvider =
    FutureProvider.autoDispose<Fetched<List<BestLeague>>>(
        (ref) => ref.watch(repositoryProvider).bestLeagues());

final h2hStandingsProvider = FutureProvider.autoDispose
    .family<Fetched<StandingsPage>, ({int league, int page})>((ref, a) =>
        ref.watch(repositoryProvider).h2hStandings(a.league, page: a.page));

final h2hMatchesProvider = FutureProvider.autoDispose
    .family<Fetched<H2hMatchesPage>, ({int league, int event, int page})>(
        (ref, a) => ref
            .watch(repositoryProvider)
            .h2hMatches(a.league, event: a.event, page: a.page));

// ----------------------------------------------------- the user's own data

/// The linked manager's profile, or null when no manager is linked.
final myEntryProvider = FutureProvider<Fetched<Entry>?>((ref) async {
  final id = ref.watch(sessionProvider.select((s) => s.managerId));
  if (id == null) return null;
  return ref.watch(repositoryProvider).entry(id);
});

final myHistoryProvider = FutureProvider<Fetched<EntryHistory>?>((ref) async {
  final id = ref.watch(sessionProvider.select((s) => s.managerId));
  if (id == null) return null;
  return ref.watch(repositoryProvider).history(id);
});

/// Authenticated squad (upcoming deadline). Null when not signed in.
final myTeamProvider = FutureProvider<Fetched<MyTeam>?>((ref) async {
  final s = ref.watch(sessionProvider);
  if (!s.signedIn || s.managerId == null) return null;
  return ref.watch(repositoryProvider).myTeam(s.managerId!);
});

/// The squad to show on "My Team":
/// * signed in → the upcoming-deadline squad from `/my-team/`
/// * otherwise → the most recent public picks.
class SquadView {
  const SquadView({
    required this.picks,
    required this.event,
    required this.isUpcoming,
    required this.activeChip,
    required this.fetchedAt,
    required this.offline,
    this.myTeam,
    this.gwPicks,
  });

  final List<Pick> picks;
  final int event;
  final bool isUpcoming;
  final String? activeChip;
  final DateTime fetchedAt;
  final bool offline;
  final MyTeam? myTeam;
  final GwPicks? gwPicks;
}

final mySquadProvider = FutureProvider<SquadView?>((ref) async {
  final s = ref.watch(sessionProvider);
  if (s.managerId == null) return null;
  final b = (await ref.watch(bootstrapProvider.future)).data;
  if (s.signedIn) {
    final mt = await ref.watch(myTeamProvider.future);
    if (mt != null) {
      final active = mt.data.chips.where((c) => c.isActive).firstOrNull;
      return SquadView(
        picks: mt.data.picks,
        event: b.nextGw ?? b.currentGw ?? 1,
        isUpcoming: true,
        activeChip: active?.name,
        fetchedAt: mt.fetchedAt,
        offline: mt.offline,
        myTeam: mt.data,
      );
    }
  }
  final gw = b.currentGw;
  if (gw == null) return null;
  final picks = await ref.watch(picksProvider((entry: s.managerId!, gw: gw)).future);
  return SquadView(
    picks: picks.data.picks,
    event: gw,
    isUpcoming: false,
    activeChip: picks.data.activeChip,
    fetchedAt: picks.fetchedAt,
    offline: picks.offline,
    gwPicks: picks.data,
  );
});

/// Season histories for a set of managers (league analysis: months, rank
/// movement, race). Key is a comma-separated id list so equal sets share a
/// cache. Requests run a few at a time to stay polite to the FPL servers.
final leagueHistoriesProvider = FutureProvider.autoDispose
    .family<Map<int, EntryHistory>, String>((ref, key) async {
  final ids = key.split(',').map(int.tryParse).whereType<int>().toList();
  final repo = ref.watch(repositoryProvider);
  final out = <int, EntryHistory>{};
  for (var i = 0; i < ids.length; i += 6) {
    final batch = ids.skip(i).take(6);
    final res = await Future.wait(batch.map((id) async {
      try {
        return (id, (await repo.history(id)).data);
      } catch (_) {
        return (id, null);
      }
    }));
    for (final (id, h) in res) {
      if (h != null) out[id] = h;
    }
  }
  return out;
});
