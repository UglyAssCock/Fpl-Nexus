import '../../core/utils/json.dart';

/// League membership as listed on `/entry/{id}/`.
class EntryLeague {
  const EntryLeague({
    required this.id,
    required this.name,
    required this.isH2h,
    required this.leagueType,
    required this.entryRank,
    required this.entryLastRank,
    required this.rankCount,
    required this.percentileRank,
  });

  final int id;
  final String name;
  final bool isH2h;

  /// 's' = system (public/global), 'x' = private invitational.
  final String leagueType;
  final int? entryRank;
  final int? entryLastRank;
  final int? rankCount;
  final int? percentileRank;

  bool get isSystem => leagueType == 's';
  bool get isPrivate => leagueType == 'x';

  /// Positive = moved up.
  int? get rankChange => (entryRank != null && entryLastRank != null && entryLastRank! > 0)
      ? entryLastRank! - entryRank!
      : null;

  factory EntryLeague.fromJson(Json j, {required bool h2h}) => EntryLeague(
        id: asInt(j['id']),
        name: asString(j['name']),
        isH2h: h2h,
        leagueType: asString(j['league_type']),
        entryRank: asIntOrNull(j['entry_rank']),
        entryLastRank: asIntOrNull(j['entry_last_rank']),
        rankCount: asIntOrNull(j['rank_count']),
        percentileRank: asIntOrNull(j['entry_percentile_rank']),
      );
}

/// A manager's public profile (`/entry/{id}/`).
class Entry {
  const Entry({
    required this.id,
    required this.teamName,
    required this.firstName,
    required this.lastName,
    required this.regionName,
    required this.regionIso,
    required this.favouriteTeam,
    required this.startedEvent,
    required this.currentEvent,
    required this.overallPoints,
    required this.overallRank,
    required this.eventPoints,
    required this.eventRank,
    required this.bank,
    required this.value,
    required this.totalTransfers,
    required this.yearsActive,
    required this.classicLeagues,
    required this.h2hLeagues,
  });

  final int id;
  final String teamName;
  final String firstName;
  final String lastName;
  final String regionName;
  final String regionIso;
  final int? favouriteTeam;
  final int startedEvent;
  final int? currentEvent;
  final int overallPoints;
  final int? overallRank;
  final int eventPoints;
  final int? eventRank;

  /// Bank and squad value at the last deadline, in tenths of a million.
  final int bank;
  final int value;
  final int totalTransfers;
  final int yearsActive;
  final List<EntryLeague> classicLeagues;
  final List<EntryLeague> h2hLeagues;

  String get managerName => '$firstName $lastName'.trim();
  String get initials {
    final a = firstName.isNotEmpty ? firstName[0] : '';
    final b = lastName.isNotEmpty ? lastName[0] : '';
    final s = (a + b).toUpperCase();
    return s.isEmpty ? '?' : s;
  }

  factory Entry.fromJson(Json j) {
    final leagues = asMap(j['leagues']);
    return Entry(
      id: asInt(j['id']),
      teamName: asString(j['name']),
      firstName: asString(j['player_first_name']),
      lastName: asString(j['player_last_name']),
      regionName: asString(j['player_region_name']),
      regionIso: asString(j['player_region_iso_code_short']),
      favouriteTeam: asIntOrNull(j['favourite_team']),
      startedEvent: asInt(j['started_event'], 1),
      currentEvent: asIntOrNull(j['current_event']),
      overallPoints: asInt(j['summary_overall_points']),
      overallRank: asIntOrNull(j['summary_overall_rank']),
      eventPoints: asInt(j['summary_event_points']),
      eventRank: asIntOrNull(j['summary_event_rank']),
      bank: asInt(j['last_deadline_bank']),
      value: asInt(j['last_deadline_value']),
      totalTransfers: asInt(j['last_deadline_total_transfers']),
      yearsActive: asInt(j['years_active']),
      classicLeagues: asMapList(leagues['classic'])
          .map((e) => EntryLeague.fromJson(e, h2h: false))
          .toList(),
      h2hLeagues: asMapList(leagues['h2h'])
          .map((e) => EntryLeague.fromJson(e, h2h: true))
          .toList(),
    );
  }
}
