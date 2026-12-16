import '../data/models/bootstrap.dart';
import '../data/models/picks.dart';

/// Pure line-up editing rules (captaincy and substitutions) used by the
/// My Team editor before anything is sent to FPL.
class LineupEditor {
  LineupEditor(this.bootstrap);
  final Bootstrap bootstrap;

  int positionOf(int element) => bootstrap.player(element)?.positionId ?? 0;

  /// FPL formation rules: exactly 1 GK, ≥3 DEF, ≥2 MID, ≥1 FWD, 11 starters.
  bool isValidFormation(List<Pick> picks) {
    final starters = picks.where((p) => p.position <= 11).toList();
    if (starters.length != 11) return false;
    final counts = <int, int>{};
    for (final p in starters) {
      final pos = positionOf(p.element);
      counts[pos] = (counts[pos] ?? 0) + 1;
    }
    return (counts[1] ?? 0) == 1 &&
        (counts[2] ?? 0) >= 3 &&
        (counts[3] ?? 0) >= 2 &&
        (counts[4] ?? 0) >= 1;
  }

  String formation(List<Pick> picks) {
    final starters = picks.where((p) => p.position <= 11);
    int n(int pos) => starters.where((p) => positionOf(p.element) == pos).length;
    return '${n(2)}-${n(3)}-${n(4)}';
  }

  List<Pick> setCaptain(List<Pick> picks, int element) {
    final target = picks.firstWhere((p) => p.element == element);
    if (target.position > 11) return picks;
    final oldCaptain = picks.where((p) => p.isCaptain).firstOrNull;
    return [
      for (final p in picks)
        if (p.element == element)
          p.copyWith(isCaptain: true, isViceCaptain: false)
        else if (p.isCaptain)
          p.copyWith(isCaptain: false, isViceCaptain: target.isViceCaptain)
        else if (p.isViceCaptain && target.isViceCaptain && oldCaptain == null)
          p.copyWith(isViceCaptain: false)
        else
          p,
    ];
  }

  List<Pick> setViceCaptain(List<Pick> picks, int element) {
    final target = picks.firstWhere((p) => p.element == element);
    if (target.position > 11) return picks;
    return [
      for (final p in picks)
        if (p.element == element)
          p.copyWith(isViceCaptain: true, isCaptain: false)
        else if (p.isViceCaptain)
          p.copyWith(isViceCaptain: false, isCaptain: target.isCaptain)
        else
          p,
    ];
  }

  /// Players that [element] may be swapped with, keeping a valid formation.
  List<int> validSwaps(List<Pick> picks, int element) {
    final a = picks.firstWhere((p) => p.element == element);
    final out = <int>[];
    for (final b in picks) {
      if (b.element == element) continue;
      // Only starter<->bench swaps, or bench<->bench reordering of outfield.
      if (a.isStarter == b.isStarter && a.isStarter) continue;
      final swapped = swap(picks, element, b.element);
      if (swapped != null && isValidFormation(swapped)) out.add(b.element);
    }
    return out;
  }

  /// Swaps two players' positions. Goalkeepers can only swap with
  /// goalkeepers, and the bench goalkeeper stays in slot 12. Captaincy moves
  /// to the incoming starter if a captain is benched.
  List<Pick>? swap(List<Pick> picks, int e1, int e2) {
    final a = picks.firstWhere((p) => p.element == e1);
    final b = picks.firstWhere((p) => p.element == e2);
    final aGk = positionOf(a.element) == 1;
    final bGk = positionOf(b.element) == 1;
    if (aGk != bGk) return null;
    if (a.isBench && b.isBench && (aGk || bGk)) return null;

    var result = [
      for (final p in picks)
        if (p.element == e1)
          p.copyWith(position: b.position)
        else if (p.element == e2)
          p.copyWith(position: a.position)
        else
          p,
    ];
    // A benched player cannot keep an armband; it passes to the player who
    // took their place in the XI.
    Pick? benchedCaptain, benchedVice;
    for (final p in result) {
      if (p.position > 11 && p.isCaptain) benchedCaptain = p;
      if (p.position > 11 && p.isViceCaptain) benchedVice = p;
    }
    if (benchedCaptain != null || benchedVice != null) {
      final partner = benchedCaptain?.element == e1 || benchedVice?.element == e1 ? e2 : e1;
      result = [
        for (final p in result)
          if (p.position > 11)
            p.copyWith(isCaptain: false, isViceCaptain: false, multiplier: 0)
          else if (p.element == partner)
            p.copyWith(
              isCaptain: benchedCaptain != null ? true : p.isCaptain,
              isViceCaptain: benchedVice != null ? true : p.isViceCaptain,
            )
          else
            p,
      ];
    }
    result = [
      for (final p in result)
        p.copyWith(multiplier: p.position > 11 ? 0 : (p.isCaptain ? 2 : 1)),
    ]..sort((x, y) => x.position.compareTo(y.position));
    return result;
  }

  /// Sorts the starting XI into FPL's expected position order
  /// (GK, DEF, MID, FWD) while keeping bench order. FPL requires starters to
  /// be listed by position.
  List<Pick> normalise(List<Pick> picks) {
    final starters = picks.where((p) => p.position <= 11).toList()
      ..sort((a, b) {
        final c = positionOf(a.element).compareTo(positionOf(b.element));
        return c != 0 ? c : a.position.compareTo(b.position);
      });
    final bench = picks.where((p) => p.position > 11).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    return [
      for (var i = 0; i < starters.length; i++) starters[i].copyWith(position: i + 1),
      for (var i = 0; i < bench.length; i++) bench[i].copyWith(position: 12 + i),
    ];
  }
}
