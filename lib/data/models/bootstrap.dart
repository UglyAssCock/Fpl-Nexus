import '../../core/utils/json.dart';

/// Position (FPL "element_type").
class Position {
  const Position({
    required this.id,
    required this.short,
    required this.singular,
    required this.plural,
    required this.squadSelect,
    required this.minPlay,
    required this.maxPlay,
  });

  final int id;
  final String short;
  final String singular;
  final String plural;
  final int squadSelect;
  final int minPlay;
  final int maxPlay;

  factory Position.fromJson(Json j) => Position(
        id: asInt(j['id']),
        short: asString(j['singular_name_short']),
        singular: asString(j['singular_name']),
        plural: asString(j['plural_name']),
        squadSelect: asInt(j['squad_select']),
        minPlay: asInt(j['squad_min_play']),
        maxPlay: asInt(j['squad_max_play']),
      );
}

class Team {
  const Team({
    required this.id,
    required this.code,
    required this.name,
    required this.shortName,
    required this.strength,
    required this.strengthHome,
    required this.strengthAway,
    required this.attackHome,
    required this.attackAway,
    required this.defenceHome,
    required this.defenceAway,
    required this.played,
    required this.win,
    required this.draw,
    required this.loss,
    required this.points,
    required this.position,
  });

  final int id;
  final int code;
  final String name;
  final String shortName;
  final int strength;
  final int strengthHome;
  final int strengthAway;
  final int attackHome;
  final int attackAway;
  final int defenceHome;
  final int defenceAway;
  final int played;
  final int win;
  final int draw;
  final int loss;
  final int points;
  final int position;

  factory Team.fromJson(Json j) => Team(
        id: asInt(j['id']),
        code: asInt(j['code']),
        name: asString(j['name']),
        shortName: asString(j['short_name']),
        strength: asInt(j['strength']),
        strengthHome: asInt(j['strength_overall_home']),
        strengthAway: asInt(j['strength_overall_away']),
        attackHome: asInt(j['strength_attack_home']),
        attackAway: asInt(j['strength_attack_away']),
        defenceHome: asInt(j['strength_defence_home']),
        defenceAway: asInt(j['strength_defence_away']),
        played: asInt(j['played']),
        win: asInt(j['win']),
        draw: asInt(j['draw']),
        loss: asInt(j['loss']),
        points: asInt(j['points']),
        position: asInt(j['position']),
      );
}

/// A player ("element").
class Player {
  const Player({
    required this.id,
    required this.code,
    required this.webName,
    required this.firstName,
    required this.secondName,
    required this.teamId,
    required this.positionId,
    required this.nowCost,
    required this.totalPoints,
    required this.eventPoints,
    required this.form,
    required this.pointsPerGame,
    required this.selectedByPercent,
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
    required this.starts,
    required this.expectedGoals,
    required this.expectedAssists,
    required this.expectedGoalInvolvements,
    required this.expectedGoalsConceded,
    required this.influence,
    required this.creativity,
    required this.threat,
    required this.ictIndex,
    required this.defensiveContribution,
    required this.transfersInEvent,
    required this.transfersOutEvent,
    required this.transfersIn,
    required this.transfersOut,
    required this.costChangeEvent,
    required this.costChangeStart,
    required this.status,
    required this.news,
    required this.chanceNextRound,
    required this.epNext,
    required this.valueSeason,
    required this.dreamteamCount,
    required this.canSelect,
    required this.removed,
    this.newsAdded,
    this.penaltiesOrder,
    this.directFreekicksOrder,
    this.cornersOrder,
    this.teamJoinDate,
    this.priceChangePercent = 0,
    this.priceProjections = const [],
    this.priceLockedUntil,
  });

  final int id;
  final int code;
  final String webName;
  final String firstName;
  final String secondName;
  final int teamId;
  final int positionId;

  /// Price in tenths of a million (FPL native unit), e.g. 62 = £6.2m.
  final int nowCost;
  final int totalPoints;
  final int eventPoints;
  final double form;
  final double pointsPerGame;
  final double selectedByPercent;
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
  final int starts;
  final double expectedGoals;
  final double expectedAssists;
  final double expectedGoalInvolvements;
  final double expectedGoalsConceded;
  final double influence;
  final double creativity;
  final double threat;
  final double ictIndex;
  final int defensiveContribution;
  final int transfersInEvent;
  final int transfersOutEvent;
  final int transfersIn;
  final int transfersOut;
  final int costChangeEvent;
  final int costChangeStart;

  /// a = available, d = doubtful, i = injured, s = suspended,
  /// u = unavailable, n = not eligible.
  final String status;
  final String news;
  final int? chanceNextRound;
  final double epNext;
  final double valueSeason;
  final int dreamteamCount;
  final bool canSelect;
  final bool removed;

  /// Official set-piece pecking order (1 = first choice), if known.
  final int? penaltiesOrder;
  final int? directFreekicksOrder;
  final int? cornersOrder;

  /// When FPL last updated [news].
  final DateTime? newsAdded;

  /// Date the player joined his current club (official).
  final DateTime? teamJoinDate;

  /// Official FPL progress towards the next price change, in percent
  /// (+100 = rise, -100 = fall).
  final double priceChangePercent;

  /// Official FPL price-change projections (tonight, +1 day, +2 days).
  final List<PriceProjection> priceProjections;
  final DateTime? priceLockedUntil;

  /// Official likelihood for tonight, -5 (fall) .. +5 (rise).
  int get priceLikelihood => priceProjections.isEmpty ? 0 : priceProjections.first.likelihood;

  String get fullName => '$firstName $secondName'.trim();
  double get price => nowCost / 10.0;
  bool get isAvailable => status == 'a';
  bool get isFlagged => status != 'a';

  /// Calculated: points per £1m.
  double get pointsPerMillion => nowCost == 0 ? 0 : totalPoints / price;

  /// Calculated: points per 90 minutes played.
  double get pointsPer90 => minutes == 0 ? 0 : totalPoints / minutes * 90;

  /// Calculated: expected goal involvements per 90 minutes.
  double get xgiPer90 =>
      minutes == 0 ? 0 : expectedGoalInvolvements / minutes * 90;

  factory Player.fromJson(Json j) => Player(
        id: asInt(j['id']),
        code: asInt(j['code']),
        webName: asString(j['web_name']),
        firstName: asString(j['first_name']),
        secondName: asString(j['second_name']),
        teamId: asInt(j['team']),
        positionId: asInt(j['element_type']),
        nowCost: asInt(j['now_cost']),
        totalPoints: asInt(j['total_points']),
        eventPoints: asInt(j['event_points']),
        form: asDouble(j['form']),
        pointsPerGame: asDouble(j['points_per_game']),
        selectedByPercent: asDouble(j['selected_by_percent']),
        minutes: asInt(j['minutes']),
        goals: asInt(j['goals_scored']),
        assists: asInt(j['assists']),
        cleanSheets: asInt(j['clean_sheets']),
        goalsConceded: asInt(j['goals_conceded']),
        saves: asInt(j['saves']),
        bonus: asInt(j['bonus']),
        bps: asInt(j['bps']),
        yellowCards: asInt(j['yellow_cards']),
        redCards: asInt(j['red_cards']),
        starts: asInt(j['starts']),
        expectedGoals: asDouble(j['expected_goals']),
        expectedAssists: asDouble(j['expected_assists']),
        expectedGoalInvolvements: asDouble(j['expected_goal_involvements']),
        expectedGoalsConceded: asDouble(j['expected_goals_conceded']),
        influence: asDouble(j['influence']),
        creativity: asDouble(j['creativity']),
        threat: asDouble(j['threat']),
        ictIndex: asDouble(j['ict_index']),
        defensiveContribution: asInt(j['defensive_contribution']),
        transfersInEvent: asInt(j['transfers_in_event']),
        transfersOutEvent: asInt(j['transfers_out_event']),
        transfersIn: asInt(j['transfers_in']),
        transfersOut: asInt(j['transfers_out']),
        costChangeEvent: asInt(j['cost_change_event']),
        costChangeStart: asInt(j['cost_change_start']),
        status: asString(j['status'], 'a'),
        news: asString(j['news']),
        chanceNextRound: asIntOrNull(j['chance_of_playing_next_round']),
        epNext: asDouble(j['ep_next']),
        valueSeason: asDouble(j['value_season']),
        dreamteamCount: asInt(j['dreamteam_count']),
        canSelect: asBool(j['can_select'], true),
        removed: asBool(j['removed']),
        newsAdded: asDate(j['news_added']),
        penaltiesOrder: asIntOrNull(j['penalties_order']),
        directFreekicksOrder: asIntOrNull(j['direct_freekicks_order']),
        cornersOrder: asIntOrNull(j['corners_and_indirect_freekicks_order']),
        teamJoinDate: asDate(j['team_join_date']),
        priceChangePercent: asDouble(j['price_change_percent']),
        priceProjections: asMapList(j['price_change_projections'])
            .map((p) => PriceProjection(
                asInt(p['offset']), asDouble(p['projected_percent']), asInt(p['likelihood'])))
            .toList(),
        priceLockedUntil: asDate(j['price_change_locked_until']),
      );
}

class PriceProjection {
  const PriceProjection(this.offsetDays, this.projectedPercent, this.likelihood);
  final int offsetDays;
  final double projectedPercent;
  final int likelihood;
}

/// A scoring phase (Overall or a month).
class Phase {
  const Phase(this.id, this.name, this.startEvent, this.stopEvent);
  final int id;
  final String name;
  final int startEvent;
  final int stopEvent;
  bool get isMonth => id != 1;
}

class ChipPlay {
  const ChipPlay(this.chipName, this.numPlayed);
  final String chipName;
  final int numPlayed;
}

/// A gameweek ("event").
class GameEvent {
  const GameEvent({
    required this.id,
    required this.name,
    required this.deadline,
    required this.averageScore,
    required this.highestScore,
    required this.finished,
    required this.dataChecked,
    required this.isPrevious,
    required this.isCurrent,
    required this.isNext,
    required this.mostSelected,
    required this.mostCaptained,
    required this.mostTransferredIn,
    required this.topElement,
    required this.topElementPoints,
    required this.transfersMade,
    required this.chipPlays,
    this.mostViceCaptained,
    this.highestScoringEntry,
  });

  final int id;
  final String name;
  final DateTime? deadline;
  final int averageScore;
  final int highestScore;
  final bool finished;
  final bool dataChecked;
  final bool isPrevious;
  final bool isCurrent;
  final bool isNext;
  final int? mostSelected;
  final int? mostCaptained;
  final int? mostTransferredIn;
  final int? topElement;
  final int topElementPoints;
  final int transfersMade;
  final List<ChipPlay> chipPlays;
  final int? mostViceCaptained;
  final int? highestScoringEntry;

  int chipCount(String chip) =>
      chipPlays.where((c) => c.chipName == chip).fold(0, (a, c) => a + c.numPlayed);

  factory GameEvent.fromJson(Json j) => GameEvent(
        id: asInt(j['id']),
        name: asString(j['name']),
        deadline: asDate(j['deadline_time']),
        averageScore: asInt(j['average_entry_score']),
        highestScore: asInt(j['highest_score']),
        finished: asBool(j['finished']),
        dataChecked: asBool(j['data_checked']),
        isPrevious: asBool(j['is_previous']),
        isCurrent: asBool(j['is_current']),
        isNext: asBool(j['is_next']),
        mostSelected: asIntOrNull(j['most_selected']),
        mostCaptained: asIntOrNull(j['most_captained']),
        mostTransferredIn: asIntOrNull(j['most_transferred_in']),
        topElement: asIntOrNull(j['top_element']),
        topElementPoints: asInt(asMap(j['top_element_info'])['points']),
        transfersMade: asInt(j['transfers_made']),
        chipPlays: asMapList(j['chip_plays'])
            .map((c) => ChipPlay(asString(c['chip_name']), asInt(c['num_played'])))
            .toList(),
        mostViceCaptained: asIntOrNull(j['most_vice_captained']),
        highestScoringEntry: asIntOrNull(j['highest_scoring_entry']),
      );
}

/// Chip definition for the season (two halves since 2025/26).
class ChipDef {
  const ChipDef({
    required this.id,
    required this.name,
    required this.number,
    required this.startEvent,
    required this.stopEvent,
    required this.chipType,
  });

  final int id;
  final String name;
  final int number;
  final int startEvent;
  final int stopEvent;
  final String chipType;

  factory ChipDef.fromJson(Json j) => ChipDef(
        id: asInt(j['id']),
        name: asString(j['name']),
        number: asInt(j['number']),
        startEvent: asInt(j['start_event']),
        stopEvent: asInt(j['stop_event']),
        chipType: asString(j['chip_type']),
      );
}

/// Squad rules from `game_settings`.
class GameRules {
  const GameRules({
    required this.squadSize,
    required this.squadPlay,
    required this.teamLimit,
    required this.totalSpend,
    required this.transferCost,
    required this.maxExtraFreeTransfers,
    required this.timezone,
  });

  final int squadSize;
  final int squadPlay;
  final int teamLimit;
  final int totalSpend;

  /// Points deducted per extra transfer.
  final int transferCost;
  final int maxExtraFreeTransfers;
  final String timezone;

  factory GameRules.fromJson(Json j) => GameRules(
        squadSize: asInt(j['squad_squadsize'], 15),
        squadPlay: asInt(j['squad_squadplay'], 11),
        teamLimit: asInt(j['squad_team_limit'], 3),
        totalSpend: asInt(j['squad_total_spend'], 1000),
        transferCost: 4,
        maxExtraFreeTransfers: asInt(j['max_extra_free_transfers'], 4),
        timezone: asString(j['timezone'], 'UTC'),
      );

  static const fallback = GameRules(
    squadSize: 15,
    squadPlay: 11,
    teamLimit: 3,
    totalSpend: 1000,
    transferCost: 4,
    maxExtraFreeTransfers: 4,
    timezone: 'UTC',
  );
}

/// Parsed `/bootstrap-static/` with fast lookups.
class Bootstrap {
  Bootstrap({
    required this.events,
    required this.teams,
    required this.players,
    required this.positions,
    required this.chips,
    required this.rules,
    required this.totalManagers,
    this.phases = const [],
  })  : teamById = {for (final t in teams) t.id: t},
        playerById = {for (final p in players) p.id: p},
        positionById = {for (final p in positions) p.id: p};

  final List<GameEvent> events;
  final List<Team> teams;
  final List<Player> players;
  final List<Position> positions;
  final List<ChipDef> chips;
  final GameRules rules;
  final int totalManagers;
  final List<Phase> phases;

  final Map<int, Team> teamById;
  final Map<int, Player> playerById;
  final Map<int, Position> positionById;

  factory Bootstrap.fromJson(Json j) => Bootstrap(
        events: mapList(j['events'], GameEvent.fromJson),
        teams: mapList(j['teams'], Team.fromJson),
        players: mapList(j['elements'], Player.fromJson),
        positions: mapList(j['element_types'], Position.fromJson),
        chips: mapList(j['chips'], ChipDef.fromJson),
        rules: j['game_settings'] is Map
            ? GameRules.fromJson(asMap(j['game_settings']))
            : GameRules.fallback,
        totalManagers: asInt(j['total_players']),
        phases: asMapList(j['phases'])
            .map((p) => Phase(asInt(p['id']), asString(p['name']),
                asInt(p['start_event']), asInt(p['stop_event'])))
            .toList(),
      );

  GameEvent? get currentEvent =>
      events.where((e) => e.isCurrent).firstOrNull;
  GameEvent? get nextEvent => events.where((e) => e.isNext).firstOrNull;
  GameEvent? get previousEvent =>
      events.where((e) => e.isPrevious).firstOrNull;

  /// The gameweek whose points are "live" or most recent. Before GW1 this
  /// is null.
  int? get currentGw => currentEvent?.id;

  /// The gameweek the next deadline belongs to.
  int? get nextGw => nextEvent?.id;

  /// Gameweek currently being played (current event not finished).
  bool get isGameweekLive {
    final c = currentEvent;
    return c != null && !c.finished;
  }

  GameEvent? eventById(int id) => events.where((e) => e.id == id).firstOrNull;

  Team? team(int id) => teamById[id];
  Player? player(int id) => playerById[id];
  String teamShort(int id) => teamById[id]?.shortName ?? '—';
  String positionShort(int id) => positionById[id]?.short ?? '—';
}
