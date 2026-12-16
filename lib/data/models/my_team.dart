import '../../core/utils/json.dart';
import 'picks.dart';

/// Chip state for the signed-in manager (from `/my-team/{id}/`).
class ChipStatus {
  const ChipStatus({
    required this.id,
    required this.name,
    required this.status,
    required this.playedBy,
    required this.startEvent,
    required this.stopEvent,
    required this.chipType,
    required this.isPending,
  });

  final int id;
  final String name;

  /// 'available', 'played', 'unavailable', 'active' or 'cancelled'.
  final String status;
  final List<int> playedBy;
  final int startEvent;
  final int stopEvent;
  final String chipType;
  final bool isPending;

  bool get isAvailable => status == 'available';
  bool get isActive => status == 'active' || isPending;

  factory ChipStatus.fromJson(Json j) => ChipStatus(
        id: asInt(j['id']),
        name: asString(j['name']),
        status: asString(j['status_for_entry'], 'unavailable'),
        playedBy: (j['played_by_entry'] is List)
            ? (j['played_by_entry'] as List).map((e) => asInt(e)).toList()
            : const [],
        startEvent: asInt(j['start_event'], 1),
        stopEvent: asInt(j['stop_event'], 38),
        chipType: asString(j['chip_type']),
        isPending: asBool(j['is_pending']),
      );
}

class TransferState {
  const TransferState({
    required this.cost,
    required this.status,
    required this.limit,
    required this.made,
    required this.bank,
    required this.value,
  });

  /// Points deducted per extra transfer.
  final int cost;

  /// 'cost' normally, 'unlimited' during Wildcard/Free Hit or pre-season.
  final String status;

  /// Free transfers available. Null when unlimited.
  final int? limit;
  final int made;
  final int bank;
  final int value;

  bool get unlimited => status == 'unlimited' || limit == null;
  int get freeRemaining => unlimited ? 99 : (limit! - made).clamp(0, 99);

  factory TransferState.fromJson(Json j) => TransferState(
        cost: asInt(j['cost'], 4),
        status: asString(j['status'], 'cost'),
        limit: asIntOrNull(j['limit']),
        made: asInt(j['made']),
        bank: asInt(j['bank']),
        value: asInt(j['value']),
      );
}

/// Authenticated squad for the upcoming deadline.
class MyTeam {
  const MyTeam(this.picks, this.chips, this.transfers);
  final List<Pick> picks;
  final List<ChipStatus> chips;
  final TransferState transfers;

  factory MyTeam.fromJson(Json j) => MyTeam(
        mapList(j['picks'], Pick.fromJson)
          ..sort((a, b) => a.position.compareTo(b.position)),
        mapList(j['chips'], ChipStatus.fromJson),
        TransferState.fromJson(asMap(j['transfers'])),
      );

  Map<int, int> get sellingPrices => {
        for (final p in picks)
          if (p.sellingPrice != null) p.element: p.sellingPrice!,
      };
}

/// `/api/me/` → the signed-in user.
class MeInfo {
  const MeInfo(this.entry, this.firstName, this.lastName);
  final int? entry;
  final String firstName;
  final String lastName;

  factory MeInfo.fromJson(Json j) {
    final p = asMap(j['player']);
    return MeInfo(asIntOrNull(p['entry']), asString(p['first_name']),
        asString(p['last_name']));
  }
}
