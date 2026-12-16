import '../data/models/bootstrap.dart';

/// FPL's own price-change outlook for a player, in five plain levels.
enum PriceOutlook {
  veryLikelyDrop('Very likely to drop'),
  likelyDrop('Likely to drop'),
  unlikely('Unlikely to change'),
  likelyRise('Likely to rise'),
  veryLikelyRise('Very likely to rise');

  const PriceOutlook(this.label);
  final String label;

  bool get isRise => this == likelyRise || this == veryLikelyRise;
  bool get isDrop => this == likelyDrop || this == veryLikelyDrop;
}

/// Maps FPL's official projection likelihood (-5..+5) to a level. When the
/// projection is missing, falls back to FPL's progress-to-change percentage.
PriceOutlook priceOutlook(Player p) {
  if (p.priceProjections.isNotEmpty) {
    final l = p.priceLikelihood;
    if (l <= -4) return PriceOutlook.veryLikelyDrop;
    if (l <= -2) return PriceOutlook.likelyDrop;
    if (l >= 4) return PriceOutlook.veryLikelyRise;
    if (l >= 2) return PriceOutlook.likelyRise;
    return PriceOutlook.unlikely;
  }
  final pct = p.priceChangePercent;
  if (pct <= -90) return PriceOutlook.veryLikelyDrop;
  if (pct <= -60) return PriceOutlook.likelyDrop;
  if (pct >= 90) return PriceOutlook.veryLikelyRise;
  if (pct >= 60) return PriceOutlook.likelyRise;
  return PriceOutlook.unlikely;
}

/// FPL's selling price rule: you keep half of any rise (rounded down to
/// £0.1m); a fall is passed on in full.
int sellingPrice({required int purchase, required int now}) =>
    now <= purchase ? now : purchase + (now - purchase) ~/ 2;

/// Pieces of an official FPL news line such as
/// "Thigh injury - Expected back 27 Dec" or "Knock - 75% chance of playing".
class InjuryNews {
  const InjuryNews({required this.type, this.expectedBack, this.chance});
  final String type;
  final String? expectedBack;
  final int? chance;

  static InjuryNews parse(String news, {String status = 'i'}) {
    final t = news.trim();
    final dash = t.indexOf(' - ');
    var type = dash > 0 ? t.substring(0, dash).trim() : t;
    final back = RegExp(r'(?:Expected back|until|Back)\s+(\d{1,2}\s+[A-Za-z]{3,9})', caseSensitive: false)
        .firstMatch(t)
        ?.group(1);
    final chance = int.tryParse(RegExp(r'(\d{1,3})% chance').firstMatch(t)?.group(1) ?? '');
    if (type.isEmpty) {
      type = switch (status) {
        's' => 'Suspended',
        'u' => 'Unavailable',
        'n' => 'Not in squad',
        'd' => 'Doubtful',
        _ => 'Injury',
      };
    } else if (dash < 0 && (back != null || chance != null)) {
      // e.g. "Suspended until 14 Dec": keep the leading words only.
      type = t.split(RegExp(r'\s+(until|Expected|-)\s*', caseSensitive: false)).first.trim();
    }
    return InjuryNews(type: type, expectedBack: back, chance: chance);
  }
}

/// Flagged players (injured, doubtful, suspended, unavailable), newest news first.
List<Player> flaggedPlayers(Bootstrap b) => b.players
    .where((p) => p.isFlagged && !p.removed && p.news.isNotEmpty)
    .toList()
  ..sort((a, z) => (z.newsAdded ?? DateTime(2000)).compareTo(a.newsAdded ?? DateTime(2000)));

/// Players most recently added to the game. FPL hands out ids in the order
/// players are added, so the highest ids are the newest.
List<Player> newlyAddedPlayers(Bootstrap b, {int limit = 40}) =>
    (b.players.where((p) => !p.removed).toList()..sort((a, z) => z.id.compareTo(a.id)))
        .take(limit)
        .toList();
