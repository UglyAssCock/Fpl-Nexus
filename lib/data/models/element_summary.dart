import '../../core/utils/json.dart';

class PlayerFixture {
  const PlayerFixture({
    required this.id,
    required this.event,
    required this.kickoff,
    required this.teamH,
    required this.teamA,
    required this.isHome,
    required this.difficulty,
  });

  final int id;
  final int? event;
  final DateTime? kickoff;
  final int teamH;
  final int teamA;
  final bool isHome;
  final int difficulty;

  int get opponent => isHome ? teamA : teamH;

  factory PlayerFixture.fromJson(Json j) => PlayerFixture(
        id: asInt(j['id']),
        event: asIntOrNull(j['event']),
        kickoff: asDate(j['kickoff_time']),
        teamH: asInt(j['team_h']),
        teamA: asInt(j['team_a']),
        isHome: asBool(j['is_home']),
        difficulty: asInt(j['difficulty'], 3),
      );
}

class PlayerGwStat {
  const PlayerGwStat({
    required this.round,
    required this.fixture,
    required this.opponent,
    required this.wasHome,
    required this.teamHScore,
    required this.teamAScore,
    required this.totalPoints,
    required this.minutes,
    required this.goals,
    required this.assists,
    required this.cleanSheets,
    required this.bonus,
    required this.bps,
    required this.expectedGoals,
    required this.expectedAssists,
    required this.value,
    required this.selected,
    required this.transfersBalance,
    required this.kickoff,
    this.goalsConceded = 0,
    this.saves = 0,
    this.yellowCards = 0,
    this.redCards = 0,
    this.starts = 0,
    this.influence = 0,
    this.creativity = 0,
    this.threat = 0,
    this.ictIndex = 0,
    this.expectedGoalInvolvements = 0,
    this.expectedGoalsConceded = 0,
    this.defensiveContribution = 0,
  });

  final int round;
  final int fixture;
  final int opponent;
  final bool wasHome;
  final int? teamHScore;
  final int? teamAScore;
  final int totalPoints;
  final int minutes;
  final int goals;
  final int assists;
  final int cleanSheets;
  final int bonus;
  final int bps;
  final double expectedGoals;
  final double expectedAssists;
  final int value;
  final int selected;
  final int transfersBalance;
  final DateTime? kickoff;
  final int goalsConceded;
  final int saves;
  final int yellowCards;
  final int redCards;
  final int starts;
  final double influence;
  final double creativity;
  final double threat;
  final double ictIndex;
  final double expectedGoalInvolvements;
  final double expectedGoalsConceded;
  final int defensiveContribution;

  /// Final score from the player's side, e.g. `2-1`.
  String get scoreline {
    final h = teamHScore, a = teamAScore;
    if (h == null || a == null) return '–';
    return wasHome ? '$h-$a' : '$a-$h';
  }

  /// W / D / L from the player's side, or null when not played yet.
  String? get result {
    final h = teamHScore, a = teamAScore;
    if (h == null || a == null) return null;
    final us = wasHome ? h : a, them = wasHome ? a : h;
    return us > them ? 'W' : us < them ? 'L' : 'D';
  }

  factory PlayerGwStat.fromJson(Json j) => PlayerGwStat(
        round: asInt(j['round']),
        fixture: asInt(j['fixture']),
        opponent: asInt(j['opponent_team']),
        wasHome: asBool(j['was_home']),
        teamHScore: asIntOrNull(j['team_h_score']),
        teamAScore: asIntOrNull(j['team_a_score']),
        totalPoints: asInt(j['total_points']),
        minutes: asInt(j['minutes']),
        goals: asInt(j['goals_scored']),
        assists: asInt(j['assists']),
        cleanSheets: asInt(j['clean_sheets']),
        bonus: asInt(j['bonus']),
        bps: asInt(j['bps']),
        expectedGoals: asDouble(j['expected_goals']),
        expectedAssists: asDouble(j['expected_assists']),
        value: asInt(j['value']),
        selected: asInt(j['selected']),
        transfersBalance: asInt(j['transfers_balance']),
        kickoff: asDate(j['kickoff_time']),
        goalsConceded: asInt(j['goals_conceded']),
        saves: asInt(j['saves']),
        yellowCards: asInt(j['yellow_cards']),
        redCards: asInt(j['red_cards']),
        starts: asInt(j['starts']),
        influence: asDouble(j['influence']),
        creativity: asDouble(j['creativity']),
        threat: asDouble(j['threat']),
        ictIndex: asDouble(j['ict_index']),
        expectedGoalInvolvements: asDouble(j['expected_goal_involvements']),
        expectedGoalsConceded: asDouble(j['expected_goals_conceded']),
        defensiveContribution: asInt(j['defensive_contribution']),
      );
}

class PlayerPastSeason {
  const PlayerPastSeason(
      this.season, this.totalPoints, this.minutes, this.goals, this.assists, this.endCost);
  final String season;
  final int totalPoints;
  final int minutes;
  final int goals;
  final int assists;
  final int endCost;

  factory PlayerPastSeason.fromJson(Json j) => PlayerPastSeason(
        asString(j['season_name']),
        asInt(j['total_points']),
        asInt(j['minutes']),
        asInt(j['goals_scored']),
        asInt(j['assists']),
        asInt(j['end_cost']),
      );
}

class ElementSummary {
  const ElementSummary(this.fixtures, this.history, this.past);
  final List<PlayerFixture> fixtures;
  final List<PlayerGwStat> history;
  final List<PlayerPastSeason> past;

  factory ElementSummary.fromJson(Json j) => ElementSummary(
        mapList(j['fixtures'], PlayerFixture.fromJson),
        mapList(j['history'], PlayerGwStat.fromJson),
        mapList(j['history_past'], PlayerPastSeason.fromJson),
      );
}
