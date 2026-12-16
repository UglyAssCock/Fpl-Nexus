import '../data/models/fixture.dart';

/// Projects bonus points from the live Bonus Points System (BPS) scores of a
/// fixture, following FPL's published rule: 3/2/1 to the top three BPS,
/// with ties sharing the higher award. Used only while official bonus has
/// not been added yet. Calculated — not an official figure.
Map<int, int> projectBonus(Fixture f) {
  final official = f.stat('bonus');
  if (official != null && (official.home.isNotEmpty || official.away.isNotEmpty)) {
    return {for (final e in [...official.home, ...official.away]) e.element: e.value};
  }
  final bps = f.stat('bps');
  if (bps == null || !f.started) return const {};
  final all = [...bps.home, ...bps.away]..sort((a, b) => b.value.compareTo(a.value));
  if (all.isEmpty) return const {};

  final result = <int, int>{};
  var award = 3;
  var i = 0;
  while (i < all.length && award > 0) {
    final score = all[i].value;
    final tied = all.where((e) => e.value == score).toList();
    for (final t in tied) {
      result[t.element] = award;
    }
    i += tied.length;
    // FPL: after a tie for first, next award is 1 (two players got 3).
    award -= tied.length;
  }
  return result;
}

/// Projected bonus for every player in the given fixtures.
Map<int, int> projectBonusForFixtures(Iterable<Fixture> fixtures) {
  final out = <int, int>{};
  for (final f in fixtures) {
    projectBonus(f).forEach((k, v) => out[k] = (out[k] ?? 0) + v);
  }
  return out;
}
