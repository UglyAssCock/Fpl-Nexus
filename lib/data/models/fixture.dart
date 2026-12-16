import '../../core/utils/json.dart';

class FixtureStat {
  const FixtureStat(this.identifier, this.home, this.away);
  final String identifier;
  final List<({int element, int value})> home;
  final List<({int element, int value})> away;

  factory FixtureStat.fromJson(Json j) {
    List<({int element, int value})> side(Object? v) => asMapList(v)
        .map((e) => (element: asInt(e['element']), value: asInt(e['value'])))
        .toList();
    return FixtureStat(asString(j['identifier']), side(j['h']), side(j['a']));
  }
}

class Fixture {
  const Fixture({
    required this.id,
    required this.event,
    required this.kickoff,
    required this.teamH,
    required this.teamA,
    required this.teamHScore,
    required this.teamAScore,
    required this.teamHDifficulty,
    required this.teamADifficulty,
    required this.started,
    required this.finished,
    required this.finishedProvisional,
    required this.minutes,
    required this.provisionalStartTime,
    required this.stats,
  });

  final int id;

  /// Null for postponed / unscheduled fixtures.
  final int? event;
  final DateTime? kickoff;
  final int teamH;
  final int teamA;
  final int? teamHScore;
  final int? teamAScore;
  final int teamHDifficulty;
  final int teamADifficulty;
  final bool started;
  final bool finished;
  final bool finishedProvisional;
  final int minutes;
  final bool provisionalStartTime;
  final List<FixtureStat> stats;

  bool get isLive => started && !finishedProvisional;
  bool get isUpcoming => !started;
  bool involves(int teamId) => teamH == teamId || teamA == teamId;
  bool isHome(int teamId) => teamH == teamId;
  int opponentOf(int teamId) => teamH == teamId ? teamA : teamH;
  int difficultyFor(int teamId) =>
      teamH == teamId ? teamHDifficulty : teamADifficulty;

  FixtureStatus get status {
    if (finished) return FixtureStatus.finished;
    if (finishedProvisional) return FixtureStatus.provisional;
    if (started) return FixtureStatus.live;
    if (kickoff == null) return FixtureStatus.unscheduled;
    return FixtureStatus.scheduled;
  }

  FixtureStat? stat(String identifier) =>
      stats.where((s) => s.identifier == identifier).firstOrNull;

  factory Fixture.fromJson(Json j) => Fixture(
        id: asInt(j['id']),
        event: asIntOrNull(j['event']),
        kickoff: asDate(j['kickoff_time']),
        teamH: asInt(j['team_h']),
        teamA: asInt(j['team_a']),
        teamHScore: asIntOrNull(j['team_h_score']),
        teamAScore: asIntOrNull(j['team_a_score']),
        teamHDifficulty: asInt(j['team_h_difficulty'], 3),
        teamADifficulty: asInt(j['team_a_difficulty'], 3),
        started: asBool(j['started']),
        finished: asBool(j['finished']),
        finishedProvisional: asBool(j['finished_provisional']),
        minutes: asInt(j['minutes']),
        provisionalStartTime: asBool(j['provisional_start_time']),
        stats: mapList(j['stats'], FixtureStat.fromJson),
      );
}

enum FixtureStatus { scheduled, unscheduled, live, provisional, finished }
