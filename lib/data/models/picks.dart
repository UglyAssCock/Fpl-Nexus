import '../../core/utils/json.dart';
import 'history.dart';

class Pick {
  const Pick({
    required this.element,
    required this.position,
    required this.multiplier,
    required this.isCaptain,
    required this.isViceCaptain,
    this.sellingPrice,
    this.purchasePrice,
    this.elementType,
  });

  final int element;

  /// 1–11 starting XI, 12–15 bench (12 = bench goalkeeper).
  final int position;
  final int multiplier;
  final bool isCaptain;
  final bool isViceCaptain;

  /// Only present on the authenticated `/my-team/` endpoint.
  final int? sellingPrice;
  final int? purchasePrice;
  final int? elementType;

  bool get isStarter => position <= 11;
  bool get isBench => position > 11;

  Pick copyWith({
    int? position,
    int? multiplier,
    bool? isCaptain,
    bool? isViceCaptain,
  }) =>
      Pick(
        element: element,
        position: position ?? this.position,
        multiplier: multiplier ?? this.multiplier,
        isCaptain: isCaptain ?? this.isCaptain,
        isViceCaptain: isViceCaptain ?? this.isViceCaptain,
        sellingPrice: sellingPrice,
        purchasePrice: purchasePrice,
        elementType: elementType,
      );

  factory Pick.fromJson(Json j) => Pick(
        element: asInt(j['element']),
        position: asInt(j['position']),
        multiplier: asInt(j['multiplier'], 1),
        isCaptain: asBool(j['is_captain']),
        isViceCaptain: asBool(j['is_vice_captain']),
        sellingPrice: asIntOrNull(j['selling_price']),
        purchasePrice: asIntOrNull(j['purchase_price']),
        elementType: asIntOrNull(j['element_type']),
      );
}

class AutoSub {
  const AutoSub(this.elementIn, this.elementOut, this.event);
  final int elementIn;
  final int elementOut;
  final int event;
  factory AutoSub.fromJson(Json j) => AutoSub(
      asInt(j['element_in']), asInt(j['element_out']), asInt(j['event']));
}

/// `/entry/{id}/event/{gw}/picks/` — public, available once the gameweek
/// deadline has passed.
class GwPicks {
  const GwPicks({
    required this.event,
    required this.activeChip,
    required this.picks,
    required this.autoSubs,
    required this.history,
  });

  final int event;
  final String? activeChip;
  final List<Pick> picks;
  final List<AutoSub> autoSubs;
  final GwHistory? history;

  Pick? get captain => picks.where((p) => p.isCaptain).firstOrNull;
  Pick? get viceCaptain => picks.where((p) => p.isViceCaptain).firstOrNull;

  factory GwPicks.fromJson(Json j, int event) => GwPicks(
        event: event,
        activeChip: asStringOrNull(j['active_chip']),
        picks: mapList(j['picks'], Pick.fromJson)
          ..sort((a, b) => a.position.compareTo(b.position)),
        autoSubs: mapList(j['automatic_subs'], AutoSub.fromJson),
        history: j['entry_history'] is Map
            ? GwHistory.fromJson(asMap(j['entry_history']))
            : null,
      );
}
