import '../core/utils/format.dart';
import '../data/models/bootstrap.dart';

enum PlayerSort {
  totalPoints('Total points', 'pts'),
  form('Form', 'form'),
  price('Price', '£'),
  selected('Selected by', 'sel%'),
  pointsPerGame('Points / game', 'ppg'),
  goals('Goals', 'G'),
  assists('Assists', 'A'),
  cleanSheets('Clean sheets', 'CS'),
  minutes('Minutes', 'min'),
  xg('Expected goals', 'xG'),
  xa('Expected assists', 'xA'),
  xgi('Expected GI', 'xGI'),
  ict('ICT index', 'ICT'),
  bonus('Bonus', 'bon'),
  transfersIn('Transfers in (GW)', 'in'),
  transfersOut('Transfers out (GW)', 'out'),
  value('Pts per £m (calc)', 'pts/£m');

  const PlayerSort(this.label, this.short);
  final String label;
  final String short;

  num valueOf(Player p) => switch (this) {
        totalPoints => p.totalPoints,
        form => p.form,
        price => p.nowCost,
        selected => p.selectedByPercent,
        pointsPerGame => p.pointsPerGame,
        goals => p.goals,
        assists => p.assists,
        cleanSheets => p.cleanSheets,
        minutes => p.minutes,
        xg => p.expectedGoals,
        xa => p.expectedAssists,
        xgi => p.expectedGoalInvolvements,
        ict => p.ictIndex,
        bonus => p.bonus,
        transfersIn => p.transfersInEvent,
        transfersOut => p.transfersOutEvent,
        value => p.pointsPerMillion,
      };

  String display(Player p) => switch (this) {
        price => Fmt.price(p.nowCost),
        selected => Fmt.pct(p.selectedByPercent),
        form || pointsPerGame || ict || value => Fmt.dec(valueOf(p).toDouble()),
        xg || xa || xgi => Fmt.dec(valueOf(p).toDouble(), digits: 2),
        transfersIn || transfersOut => Fmt.compact(valueOf(p)),
        _ => '${valueOf(p)}',
      };

  bool get isCalculated => this == value;
}

/// Immutable filter description for the player database / transfer search.
class PlayerQuery {
  const PlayerQuery({
    this.search = '',
    this.position,
    this.teamId,
    this.maxPrice,
    this.minPrice,
    this.sort = PlayerSort.totalPoints,
    this.descending = true,
    this.availableOnly = false,
    this.minMinutes = 0,
  });

  final String search;
  final int? position;
  final int? teamId;

  /// Tenths of a million.
  final int? maxPrice;
  final int? minPrice;
  final PlayerSort sort;
  final bool descending;
  final bool availableOnly;
  final int minMinutes;

  PlayerQuery copyWith({
    String? search,
    int? Function()? position,
    int? Function()? teamId,
    int? Function()? maxPrice,
    int? Function()? minPrice,
    PlayerSort? sort,
    bool? descending,
    bool? availableOnly,
    int? minMinutes,
  }) =>
      PlayerQuery(
        search: search ?? this.search,
        position: position != null ? position() : this.position,
        teamId: teamId != null ? teamId() : this.teamId,
        maxPrice: maxPrice != null ? maxPrice() : this.maxPrice,
        minPrice: minPrice != null ? minPrice() : this.minPrice,
        sort: sort ?? this.sort,
        descending: descending ?? this.descending,
        availableOnly: availableOnly ?? this.availableOnly,
        minMinutes: minMinutes ?? this.minMinutes,
      );

  bool get hasFilters =>
      position != null ||
      teamId != null ||
      maxPrice != null ||
      minPrice != null ||
      availableOnly ||
      minMinutes > 0;

  static String _fold(String s) {
    const from = 'áàâäãåçéèêëíìîïñóòôöõøúùûüýÿšžćčđłńśźżğışÁÀÂÄÃÅÇÉÈÊËÍÌÎÏÑÓÒÔÖÕØÚÙÛÜÝŠŽĆČĐŁŃŚŹŻ';
    const to = 'aaaaaaceeeeiiiinoooooouuuuyyszccdlnszzgisaaaaaaceeeeiiiinoooooouuuuyszccdlnszz';
    final b = StringBuffer();
    for (final ch in s.toLowerCase().split('')) {
      final i = from.indexOf(ch);
      b.write(i >= 0 && i < to.length ? to[i] : ch);
    }
    return b.toString();
  }

  List<Player> apply(Bootstrap b, [Iterable<Player>? source]) {
    final q = _fold(search.trim());
    final list = (source ?? b.players).where((p) {
      if (p.removed) return false;
      if (position != null && p.positionId != position) return false;
      if (teamId != null && p.teamId != teamId) return false;
      if (maxPrice != null && p.nowCost > maxPrice!) return false;
      if (minPrice != null && p.nowCost < minPrice!) return false;
      if (availableOnly && !p.isAvailable) return false;
      if (p.minutes < minMinutes) return false;
      if (q.isNotEmpty) {
        final hay = _fold('${p.webName} ${p.firstName} ${p.secondName} ${b.teamShort(p.teamId)} ${b.team(p.teamId)?.name ?? ''}');
        if (!q.split(RegExp(r'\s+')).every(hay.contains)) return false;
      }
      return true;
    }).toList();
    list.sort((a, c) {
      final r = sort.valueOf(a).compareTo(sort.valueOf(c));
      final ordered = descending ? -r : r;
      return ordered != 0 ? ordered : c.totalPoints.compareTo(a.totalPoints);
    });
    return list;
  }
}
