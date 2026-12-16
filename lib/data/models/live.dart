import '../../core/utils/json.dart';

class LiveExplain {
  const LiveExplain(this.fixture, this.identifier, this.points, this.value);
  final int fixture;
  final String identifier;
  final int points;
  final int value;
}

class LiveElement {
  const LiveElement({
    required this.id,
    required this.minutes,
    required this.goals,
    required this.assists,
    required this.cleanSheets,
    required this.goalsConceded,
    required this.saves,
    required this.bonus,
    required this.bps,
    required this.yellowCards,
    required this.redCards,
    required this.totalPoints,
    required this.expectedGoals,
    required this.expectedAssists,
    required this.defensiveContribution,
    required this.inDreamteam,
    required this.explain,
    this.starts = 0,
  });

  final int id;
  final int minutes;
  final int goals;
  final int assists;
  final int cleanSheets;
  final int goalsConceded;
  final int saves;
  final int bonus;
  final int bps;
  final int yellowCards;
  final int redCards;
  final int totalPoints;
  final double expectedGoals;
  final double expectedAssists;
  final int defensiveContribution;
  final bool inDreamteam;
  final List<LiveExplain> explain;

  /// Matches started this gameweek (0 = came off the bench or did not play).
  final int starts;

  /// Minutes / points in one fixture (double gameweeks have two).
  int minutesIn(int fixture) =>
      explain.where((e) => e.fixture == fixture && e.identifier == 'minutes').fold(0, (a, e) => a + e.value);
  int pointsIn(int fixture) => explain.where((e) => e.fixture == fixture).fold(0, (a, e) => a + e.points);

  Set<int> get fixtureIds => explain.map((e) => e.fixture).toSet();

  factory LiveElement.fromJson(Json j) {
    final s = asMap(j['stats']);
    final explain = <LiveExplain>[];
    for (final fx in asMapList(j['explain'])) {
      final fid = asInt(fx['fixture']);
      for (final st in asMapList(fx['stats'])) {
        explain.add(LiveExplain(fid, asString(st['identifier']),
            asInt(st['points']), asInt(st['value'])));
      }
    }
    return LiveElement(
      id: asInt(j['id']),
      minutes: asInt(s['minutes']),
      goals: asInt(s['goals_scored']),
      assists: asInt(s['assists']),
      cleanSheets: asInt(s['clean_sheets']),
      goalsConceded: asInt(s['goals_conceded']),
      saves: asInt(s['saves']),
      bonus: asInt(s['bonus']),
      bps: asInt(s['bps']),
      yellowCards: asInt(s['yellow_cards']),
      redCards: asInt(s['red_cards']),
      totalPoints: asInt(s['total_points']),
      expectedGoals: asDouble(s['expected_goals']),
      expectedAssists: asDouble(s['expected_assists']),
      defensiveContribution: asInt(s['defensive_contribution']),
      inDreamteam: asBool(s['in_dreamteam']),
      explain: explain,
      starts: asInt(s['starts']),
    );
  }
}

class LiveEvent {
  LiveEvent(this.event, List<LiveElement> elements)
      : elements = {for (final e in elements) e.id: e};

  final int event;
  final Map<int, LiveElement> elements;

  LiveElement? operator [](int id) => elements[id];

  factory LiveEvent.fromJson(Json j, int event) =>
      LiveEvent(event, mapList(j['elements'], LiveElement.fromJson));
}
