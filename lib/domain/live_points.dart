import '../data/models/bootstrap.dart';
import '../data/models/fixture.dart';
import '../data/models/live.dart';
import '../data/models/picks.dart';

enum PlayerLiveState { notStarted, playing, finished, didNotPlay }

class LivePickRow {
  const LivePickRow({
    required this.pick,
    required this.player,
    required this.live,
    required this.points,
    required this.state,
    required this.autoSubbedIn,
    required this.autoSubbedOut,
    required this.effectiveMultiplier,
  });

  final Pick pick;
  final Player? player;
  final LiveElement? live;

  /// Raw (un-multiplied) points.
  final int points;
  final PlayerLiveState state;
  final bool autoSubbedIn;
  final bool autoSubbedOut;
  final int effectiveMultiplier;

  int get contribution => points * effectiveMultiplier;
}

/// Calculated live score for a squad. Everything here is derived by the app
/// from official live data and is labelled "provisional" in the UI — the
/// official score is only final once FPL confirms bonus and auto-subs.
class LiveTeamScore {
  const LiveTeamScore({
    required this.rows,
    required this.total,
    required this.benchPoints,
    required this.transferCost,
    required this.playersPlaying,
    required this.playersYetToPlay,
    required this.captainPoints,
    required this.autoSubsEstimated,
  });

  final List<LivePickRow> rows;
  final int total;
  final int benchPoints;
  final int transferCost;
  final int playersPlaying;
  final int playersYetToPlay;
  final int captainPoints;
  final bool autoSubsEstimated;

  int get netTotal => total - transferCost;
}

class LivePointsCalculator {
  LivePointsCalculator(this.bootstrap, this.live, this.fixtures);

  final Bootstrap bootstrap;
  final LiveEvent live;

  /// Fixtures of the gameweek being calculated.
  final List<Fixture> fixtures;

  PlayerLiveState stateOf(int elementId) {
    final p = bootstrap.player(elementId);
    if (p == null) return PlayerLiveState.notStarted;
    final teamFixtures = fixtures.where((f) => f.involves(p.teamId)).toList();
    if (teamFixtures.isEmpty) return PlayerLiveState.didNotPlay; // blank
    final l = live[elementId];
    final minutes = l?.minutes ?? 0;
    final anyLive = teamFixtures.any((f) => f.isLive);
    final allDone = teamFixtures.every((f) => f.finishedProvisional || f.finished);
    if (anyLive && minutes > 0) return PlayerLiveState.playing;
    if (allDone) {
      return minutes > 0 ? PlayerLiveState.finished : PlayerLiveState.didNotPlay;
    }
    if (minutes > 0) return PlayerLiveState.playing;
    if (anyLive) return PlayerLiveState.playing;
    return PlayerLiveState.notStarted;
  }

  LiveTeamScore score(GwPicks gw, {bool estimateAutoSubs = true}) {
    final chip = gw.activeChip;
    final benchBoost = chip == 'bboost';
    final starters = gw.picks.where((p) => p.isStarter).toList();
    final bench = gw.picks.where((p) => p.isBench).toList()
      ..sort((a, b) => a.position.compareTo(b.position));

    // Official auto-subs (if FPL already processed them)
    final officialIn = gw.autoSubs.map((a) => a.elementIn).toSet();
    final officialOut = gw.autoSubs.map((a) => a.elementOut).toSet();

    final subIn = <int>{...officialIn};
    final subOut = <int>{...officialOut};
    var estimated = false;

    if (estimateAutoSubs && !benchBoost && gw.autoSubs.isEmpty) {
      // Estimate auto-subs for starters who did not play once all their
      // fixtures are over. Mirrors FPL's published rules: bench order,
      // goalkeeper only for goalkeeper, formation minimums (1 GK, 3 DEF,
      // 2 MID, 1 FWD).
      var lineup = starters.map((p) => p.element).toList();
      final usedBench = <int>{};
      for (final s in starters) {
        if (stateOf(s.element) != PlayerLiveState.didNotPlay) continue;
        final sPos = bootstrap.player(s.element)?.positionId;
        for (final b in bench) {
          if (usedBench.contains(b.element)) continue;
          final bState = stateOf(b.element);
          if (bState == PlayerLiveState.didNotPlay ||
              bState == PlayerLiveState.notStarted) {
            continue;
          }
          final bPos = bootstrap.player(b.element)?.positionId;
          if ((sPos == 1) != (bPos == 1)) continue;
          final candidate = [...lineup]..[lineup.indexOf(s.element)] = b.element;
          if (!_validFormation(candidate)) continue;
          lineup = candidate;
          usedBench.add(b.element);
          subIn.add(b.element);
          subOut.add(s.element);
          estimated = true;
          break;
        }
      }
    }

    // Captaincy: if captain did not play, vice gets the armband.
    final captain = gw.captain;
    final vice = gw.viceCaptain;
    final capMultiplier = chip == '3xc' ? 3 : 2;
    var armband = captain?.element;
    if (captain != null &&
        stateOf(captain.element) == PlayerLiveState.didNotPlay &&
        vice != null &&
        stateOf(vice.element) != PlayerLiveState.didNotPlay) {
      armband = vice.element;
    }

    final rows = <LivePickRow>[];
    var total = 0;
    var benchPts = 0;
    var playing = 0;
    var yet = 0;
    var capPts = 0;
    for (final p in gw.picks) {
      final l = live[p.element];
      final pts = l?.totalPoints ?? 0;
      final counts = benchBoost
          ? true
          : (p.isStarter && !subOut.contains(p.element)) ||
              subIn.contains(p.element);
      var mult = counts ? 1 : 0;
      if (counts && p.element == armband) mult = capMultiplier;
      final st = stateOf(p.element);
      if (counts) {
        total += pts * mult;
        if (st == PlayerLiveState.playing) playing++;
        if (st == PlayerLiveState.notStarted) yet++;
      } else {
        benchPts += pts;
      }
      if (p.element == armband) capPts = pts * mult;
      rows.add(LivePickRow(
        pick: p,
        player: bootstrap.player(p.element),
        live: l,
        points: pts,
        state: st,
        autoSubbedIn: subIn.contains(p.element),
        autoSubbedOut: subOut.contains(p.element),
        effectiveMultiplier: mult,
      ));
    }

    return LiveTeamScore(
      rows: rows,
      total: total,
      benchPoints: benchPts,
      transferCost: gw.history?.transfersCost ?? 0,
      playersPlaying: playing,
      playersYetToPlay: yet,
      captainPoints: capPts,
      autoSubsEstimated: estimated,
    );
  }

  bool _validFormation(List<int> lineup) {
    final counts = <int, int>{};
    for (final id in lineup) {
      final pos = bootstrap.player(id)?.positionId ?? 0;
      counts[pos] = (counts[pos] ?? 0) + 1;
    }
    return (counts[1] ?? 0) == 1 &&
        (counts[2] ?? 0) >= 3 &&
        (counts[3] ?? 0) >= 2 &&
        (counts[4] ?? 0) >= 1;
  }
}
