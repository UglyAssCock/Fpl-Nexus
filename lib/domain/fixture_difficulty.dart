import '../data/models/bootstrap.dart';
import '../data/models/fixture.dart';

class TeamFixtureCell {
  const TeamFixtureCell(this.opponent, this.isHome, this.difficulty, this.fixture);
  final int opponent;
  final bool isHome;

  /// Official FPL fixture difficulty rating (1–5).
  final int difficulty;
  final Fixture fixture;
}

/// Builds the fixture difficulty matrix from official FDR values.
class FixtureDifficulty {
  FixtureDifficulty(this.bootstrap, this.fixtures);
  final Bootstrap bootstrap;
  final List<Fixture> fixtures;

  /// For each gameweek in [fromGw, fromGw+count), the list of fixtures a team
  /// plays (empty = blank, 2+ = double gameweek).
  Map<int, List<TeamFixtureCell>> forTeam(int teamId, int fromGw, int count) {
    final out = <int, List<TeamFixtureCell>>{};
    for (var gw = fromGw; gw < fromGw + count && gw <= 38; gw++) {
      out[gw] = fixtures
          .where((f) => f.event == gw && f.involves(teamId))
          .map((f) => TeamFixtureCell(
              f.opponentOf(teamId), f.isHome(teamId), f.difficultyFor(teamId), f))
          .toList();
    }
    return out;
  }

  /// Calculated: mean FDR over the window (blank gameweeks count as 5,
  /// each extra fixture in a double gameweek lowers the score).
  double averageDifficulty(int teamId, int fromGw, int count) {
    final m = forTeam(teamId, fromGw, count);
    if (m.isEmpty) return 0;
    var sum = 0.0;
    var n = 0;
    for (final cells in m.values) {
      if (cells.isEmpty) {
        sum += 5;
        n++;
      } else {
        for (final c in cells) {
          sum += c.difficulty;
          n++;
        }
        if (cells.length > 1) sum -= 1.5 * (cells.length - 1);
      }
    }
    return n == 0 ? 0 : sum / n;
  }

  /// Teams sorted from easiest to hardest run of fixtures.
  List<Team> teamsByEase(int fromGw, int count) {
    final list = [...bootstrap.teams];
    list.sort((a, b) => averageDifficulty(a.id, fromGw, count)
        .compareTo(averageDifficulty(b.id, fromGw, count)));
    return list;
  }

  List<TeamFixtureCell> upcomingForTeam(int teamId, {int limit = 5}) {
    final list = fixtures
        .where((f) => !f.started && f.involves(teamId) && f.event != null)
        .toList()
      ..sort((a, b) => (a.event ?? 99).compareTo(b.event ?? 99));
    return list
        .take(limit)
        .map((f) => TeamFixtureCell(
            f.opponentOf(teamId), f.isHome(teamId), f.difficultyFor(teamId), f))
        .toList();
  }
}

/// Simple derived league table stats from finished fixtures. Calculated by
/// the app, not provided by FPL.
class TeamFormRow {
  TeamFormRow(this.team);
  final Team team;
  int played = 0, won = 0, drawn = 0, lost = 0, gf = 0, ga = 0, cleanSheets = 0;
  final List<String> form = [];

  int get points => won * 3 + drawn;
  int get gd => gf - ga;
}

List<TeamFormRow> computeTeamTable(Bootstrap b, List<Fixture> fixtures) {
  final rows = {for (final t in b.teams) t.id: TeamFormRow(t)};
  final done = fixtures
      .where((f) => (f.finished || f.finishedProvisional) &&
          f.teamHScore != null && f.teamAScore != null)
      .toList()
    ..sort((a, b) => (a.kickoff ?? DateTime(2000)).compareTo(b.kickoff ?? DateTime(2000)));
  for (final f in done) {
    final h = rows[f.teamH], a = rows[f.teamA];
    if (h == null || a == null) continue;
    final hs = f.teamHScore!, as = f.teamAScore!;
    h
      ..played += 1
      ..gf += hs
      ..ga += as;
    a
      ..played += 1
      ..gf += as
      ..ga += hs;
    if (as == 0) h.cleanSheets++;
    if (hs == 0) a.cleanSheets++;
    if (hs > as) {
      h.won++;
      a.lost++;
      h.form.add('W');
      a.form.add('L');
    } else if (hs < as) {
      a.won++;
      h.lost++;
      h.form.add('L');
      a.form.add('W');
    } else {
      h.drawn++;
      a.drawn++;
      h.form.add('D');
      a.form.add('D');
    }
  }
  final list = rows.values.toList()
    ..sort((x, y) {
      final c = y.points.compareTo(x.points);
      if (c != 0) return c;
      final d = y.gd.compareTo(x.gd);
      if (d != 0) return d;
      return y.gf.compareTo(x.gf);
    });
  return list;
}
