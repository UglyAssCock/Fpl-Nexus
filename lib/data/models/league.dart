import '../../core/utils/json.dart';

class LeagueInfo {
  const LeagueInfo({
    required this.id,
    required this.name,
    required this.leagueType,
    required this.scoring,
    required this.startEvent,
    required this.closed,
  });

  final int id;
  final String name;
  final String leagueType;

  /// 'c' = classic, 'h' = head-to-head.
  final String scoring;
  final int startEvent;
  final bool closed;

  bool get isH2h => scoring == 'h';

  factory LeagueInfo.fromJson(Json j) => LeagueInfo(
        id: asInt(j['id']),
        name: asString(j['name']),
        leagueType: asString(j['league_type']),
        scoring: asString(j['scoring'], 'c'),
        startEvent: asInt(j['start_event'], 1),
        closed: asBool(j['closed']),
      );
}

class StandingRow {
  const StandingRow({
    required this.entry,
    required this.entryName,
    required this.playerName,
    required this.rank,
    required this.lastRank,
    required this.total,
    required this.eventTotal,
    this.matchesPlayed,
    this.matchesWon,
    this.matchesDrawn,
    this.matchesLost,
    this.pointsFor,
  });

  final int entry;
  final String entryName;
  final String playerName;
  final int rank;
  final int lastRank;

  /// Classic: total points. H2H: league points.
  final int total;
  final int? eventTotal;
  final int? matchesPlayed;
  final int? matchesWon;
  final int? matchesDrawn;
  final int? matchesLost;
  final int? pointsFor;

  /// Positive = climbed.
  int get rankChange => lastRank == 0 ? 0 : lastRank - rank;

  factory StandingRow.fromJson(Json j) => StandingRow(
        entry: asInt(j['entry']),
        entryName: asString(j['entry_name']),
        playerName: asString(j['player_name']),
        rank: asInt(j['rank']),
        lastRank: asInt(j['last_rank']),
        total: asInt(j['total']),
        eventTotal: asIntOrNull(j['event_total']),
        matchesPlayed: asIntOrNull(j['matches_played']),
        matchesWon: asIntOrNull(j['matches_won']),
        matchesDrawn: asIntOrNull(j['matches_drawn']),
        matchesLost: asIntOrNull(j['matches_lost']),
        pointsFor: asIntOrNull(j['points_for']),
      );
}

/// A manager who joined a league but is not ranked yet.
class NewEntry {
  const NewEntry(this.entry, this.entryName, this.playerName, this.joined);
  final int entry;
  final String entryName;
  final String playerName;
  final DateTime? joined;

  factory NewEntry.fromJson(Json j) => NewEntry(
        asInt(j['entry']),
        asString(j['entry_name']),
        '${asString(j['player_first_name'])} ${asString(j['player_last_name'])}'.trim(),
        asDate(j['joined_time']),
      );
}

class StandingsPage {
  const StandingsPage({
    required this.league,
    required this.rows,
    required this.page,
    required this.hasNext,
    this.newEntries = const [],
    this.newEntriesHasNext = false,
    this.hasCup = false,
    this.cupLeague,
    this.lastUpdated,
  });

  final LeagueInfo league;
  final List<StandingRow> rows;
  final int page;
  final bool hasNext;
  final List<NewEntry> newEntries;
  final bool newEntriesHasNext;
  final bool hasCup;
  final int? cupLeague;
  final DateTime? lastUpdated;

  factory StandingsPage.fromJson(Json j) {
    final st = asMap(j['standings']);
    final ne = asMap(j['new_entries']);
    final lg = asMap(j['league']);
    return StandingsPage(
      league: LeagueInfo.fromJson(lg),
      rows: mapList(st['results'], StandingRow.fromJson),
      page: asInt(st['page'], 1),
      hasNext: asBool(st['has_next']),
      newEntries: mapList(ne['results'], NewEntry.fromJson),
      newEntriesHasNext: asBool(ne['has_next']),
      hasCup: asBool(lg['has_cup']),
      cupLeague: asIntOrNull(lg['cup_league']),
      lastUpdated: asDate(j['last_updated_data']),
    );
  }
}

class H2hMatch {
  const H2hMatch({
    required this.id,
    required this.event,
    required this.entry1,
    required this.entry1Name,
    required this.entry1Player,
    required this.entry1Points,
    required this.entry2,
    required this.entry2Name,
    required this.entry2Player,
    required this.entry2Points,
    required this.isBye,
    required this.winner,
    this.league,
    this.isKnockout = false,
    this.knockoutName = '',
    this.tiebreak,
  });

  final int id;
  final int event;
  final int? entry1;
  final String entry1Name;
  final String entry1Player;
  final int entry1Points;
  final int? entry2;
  final String entry2Name;
  final String entry2Player;
  final int entry2Points;
  final bool isBye;
  final int? winner;
  final int? league;
  final bool isKnockout;
  final String knockoutName;
  final String? tiebreak;

  bool involves(int entry) => entry1 == entry || entry2 == entry;
  int? opponentOf(int entry) => entry1 == entry ? entry2 : entry1;

  factory H2hMatch.fromJson(Json j) => H2hMatch(
        id: asInt(j['id']),
        event: asInt(j['event']),
        entry1: asIntOrNull(j['entry_1_entry']),
        entry1Name: asString(j['entry_1_name']),
        entry1Player: asString(j['entry_1_player_name']),
        entry1Points: asInt(j['entry_1_points']),
        entry2: asIntOrNull(j['entry_2_entry']),
        entry2Name: asString(j['entry_2_name'], 'BYE'),
        entry2Player: asString(j['entry_2_player_name']),
        entry2Points: asInt(j['entry_2_points']),
        isBye: asBool(j['is_bye']),
        winner: asIntOrNull(j['winner']),
        league: asIntOrNull(j['league']),
        isKnockout: asBool(j['is_knockout']),
        knockoutName: asString(j['knockout_name']),
        tiebreak: j['tiebreak'] == null ? null : '${j['tiebreak']}',
      );
}

class H2hMatchesPage {
  const H2hMatchesPage(this.matches, this.page, this.hasNext);
  final List<H2hMatch> matches;
  final int page;
  final bool hasNext;

  factory H2hMatchesPage.fromJson(Json j) => H2hMatchesPage(
      mapList(j['results'], H2hMatch.fromJson),
      asInt(j['page'], 1),
      asBool(j['has_next']));
}

/// Official "Team of the Week" / "Team of the Season".
class DreamTeam {
  const DreamTeam(this.picks, this.topPlayer, this.topPoints);
  final List<({int element, int points, int position})> picks;
  final int? topPlayer;
  final int topPoints;

  int get totalPoints => picks.fold(0, (a, p) => a + p.points);

  factory DreamTeam.fromJson(Json j) => DreamTeam(
        [
          for (final p in asMapList(j['team']))
            (element: asInt(p['element']), points: asInt(p['points']), position: asInt(p['position']))
        ]..sort((a, b) => a.position.compareTo(b.position)),
        asIntOrNull(asMap(j['top_player'])['id']),
        asInt(asMap(j['top_player'])['points']),
      );
}

class ValuableTeam {
  const ValuableTeam(this.entry, this.name, this.playerName, this.valueWithBank, this.totalTransfers);
  final int entry;
  final String name;
  final String playerName;
  final int valueWithBank;
  final int totalTransfers;

  factory ValuableTeam.fromJson(Json j) => ValuableTeam(asInt(j['entry']), asString(j['name']),
      asString(j['player_name']), asInt(j['value_with_bank']), asInt(j['total_transfers']));
}

class BestLeague {
  const BestLeague(this.league, this.name, this.entries, this.averageScore);
  final int league;
  final String name;
  final int entries;
  final double averageScore;

  factory BestLeague.fromJson(Json j) => BestLeague(
      asInt(j['league']), asString(j['name']), asInt(j['entries']), asDouble(j['average_score']));
}
