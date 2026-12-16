import '../../core/utils/json.dart';

/// One gameweek row of `/entry/{id}/history/` → `current`, also used for
/// `entry_history` inside picks.
class GwHistory {
  const GwHistory({
    required this.event,
    required this.points,
    required this.totalPoints,
    required this.rank,
    required this.overallRank,
    required this.bank,
    required this.value,
    required this.transfers,
    required this.transfersCost,
    required this.pointsOnBench,
    required this.percentileRank,
  });

  final int event;
  final int points;
  final int totalPoints;
  final int? rank;
  final int? overallRank;
  final int bank;
  final int value;
  final int transfers;
  final int transfersCost;
  final int pointsOnBench;
  final int? percentileRank;

  /// Points after the transfer hit.
  int get netPoints => points - transfersCost;

  factory GwHistory.fromJson(Json j) => GwHistory(
        event: asInt(j['event']),
        points: asInt(j['points']),
        totalPoints: asInt(j['total_points']),
        rank: asIntOrNull(j['rank']),
        overallRank: asIntOrNull(j['overall_rank']),
        bank: asInt(j['bank']),
        value: asInt(j['value']),
        transfers: asInt(j['event_transfers']),
        transfersCost: asInt(j['event_transfers_cost']),
        pointsOnBench: asInt(j['points_on_bench']),
        percentileRank: asIntOrNull(j['percentile_rank']),
      );
}

class PastSeason {
  const PastSeason(this.season, this.totalPoints, this.rank);
  final String season;
  final int totalPoints;
  final int? rank;

  factory PastSeason.fromJson(Json j) => PastSeason(asString(j['season_name']),
      asInt(j['total_points']), asIntOrNull(j['rank']));
}

class ChipUsage {
  const ChipUsage(this.name, this.event, this.time);
  final String name;
  final int event;
  final DateTime? time;

  factory ChipUsage.fromJson(Json j) =>
      ChipUsage(asString(j['name']), asInt(j['event']), asDate(j['time']));
}

class EntryHistory {
  const EntryHistory(this.current, this.past, this.chips);
  final List<GwHistory> current;
  final List<PastSeason> past;
  final List<ChipUsage> chips;

  factory EntryHistory.fromJson(Json j) => EntryHistory(
        mapList(j['current'], GwHistory.fromJson),
        mapList(j['past'], PastSeason.fromJson),
        mapList(j['chips'], ChipUsage.fromJson),
      );

  GwHistory? get best => current.isEmpty
      ? null
      : current.reduce((a, b) => b.points > a.points ? b : a);
  GwHistory? get worst => current.isEmpty
      ? null
      : current.reduce((a, b) => b.points < a.points ? b : a);
  double get averagePoints => current.isEmpty
      ? 0
      : current.fold<int>(0, (s, e) => s + e.points) / current.length;
  int get totalHits => current.fold<int>(0, (s, e) => s + e.transfersCost);
  int get totalBenchPoints =>
      current.fold<int>(0, (s, e) => s + e.pointsOnBench);
  int get totalTransfers => current.fold<int>(0, (s, e) => s + e.transfers);
}

class TransferRecord {
  const TransferRecord({
    required this.elementIn,
    required this.elementInCost,
    required this.elementOut,
    required this.elementOutCost,
    required this.event,
    required this.time,
  });

  final int elementIn;
  final int elementInCost;
  final int elementOut;
  final int elementOutCost;
  final int event;
  final DateTime? time;

  factory TransferRecord.fromJson(Json j) => TransferRecord(
        elementIn: asInt(j['element_in']),
        elementInCost: asInt(j['element_in_cost']),
        elementOut: asInt(j['element_out']),
        elementOutCost: asInt(j['element_out_cost']),
        event: asInt(j['event']),
        time: asDate(j['time']),
      );
}
