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

  /// Matches counted, oldest first (same order as [form]).
  final List<Fixture> matches = [];

  int get points => won * 3 + drawn;

  void _add(int scored, int conceded, Fixture f) {
    played++;
    gf += scored;
    ga += conceded;
    if (conceded == 0) cleanSheets++;
    matches.add(f);
    if (scored > conceded) {
      won++;
      form.add('W');
    } else if (scored < conceded) {
      lost++;
      form.add('L');
    } else {
      drawn++;
      form.add('D');
    }
  }
  int get gd => gf - ga;
}

/// Which matches count towards a table.
enum TableVenue { all, home, away }

/// League table calculated from finished (and provisionally finished)
/// fixtures. Sorted by points, goal difference, goals scored, then name.
/// Points deductions are not known to FPL and are not applied.
List<TeamFormRow> computeTeamTable(Bootstrap b, List<Fixture> fixtures,
    {TableVenue venue = TableVenue.all}) {
  final countHome = venue != TableVenue.away;
  final countAway = venue != TableVenue.home;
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
    if (countHome) h._add(hs, as, f);
    if (countAway) a._add(as, hs, f);
  }
  final list = rows.values.toList()
    ..sort((x, y) {
      final c = y.points.compareTo(x.points);
      if (c != 0) return c;
      final d = y.gd.compareTo(x.gd);
      if (d != 0) return d;
      final g = y.gf.compareTo(x.gf);
      if (g != 0) return g;
      return x.team.name.compareTo(y.team.name);
    });
  return list;
}
