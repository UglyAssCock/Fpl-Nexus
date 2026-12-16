import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/data/models/element_summary.dart';
import 'package:nexus_xi/data/models/entry.dart';
import 'package:nexus_xi/data/models/history.dart';
import 'package:nexus_xi/data/models/league.dart';
import 'package:nexus_xi/data/models/live.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Bootstrap (real bootstrap-static sample)', () {
    final b = loadBootstrap();

    test('parses events, teams, positions, chips and rules', () {
      expect(b.events, hasLength(38));
      expect(b.teams, hasLength(20));
      expect(b.positions.map((p) => p.id), [1, 2, 3, 4]);
      expect(b.chips, isNotEmpty);
      expect(b.rules.squadSize, 15);
      expect(b.rules.teamLimit, 3);
      expect(b.totalManagers, greaterThan(1000000));
    });

    test('identifies current and next gameweek', () {
      expect(b.currentGw, 15);
      expect(b.nextGw, 16);
      expect(b.nextEvent!.deadline, isNotNull);
      expect(b.nextEvent!.deadline!.isAfter(b.currentEvent!.deadline!), isTrue);
    });

    test('players carry prices in tenths and derived metrics', () {
      for (final p in b.players) {
        expect(p.nowCost, greaterThan(30));
        expect(b.team(p.teamId), isNotNull, reason: 'team ${p.teamId} of ${p.webName}');
        expect(p.positionId, inInclusiveRange(1, 5));
      }
      final top = b.players.reduce((a, c) => a.totalPoints >= c.totalPoints ? a : c);
      expect(top.pointsPerMillion, closeTo(top.totalPoints / (top.nowCost / 10), 1e-9));
      expect(b.teamShort(top.teamId), hasLength(3));
    });
  });

  test('Fixtures parse with difficulty and stats', () {
    final fixtures = loadFixtures();
    expect(fixtures, isNotEmpty);
    final finished = fixtures.where((f) => f.finished).toList();
    expect(finished, isNotEmpty);
    final f = finished.first;
    expect(f.teamHScore, isNotNull);
    expect(f.difficultyFor(f.teamH), inInclusiveRange(1, 5));
    expect(f.opponentOf(f.teamH), f.teamA);
    expect(f.stat('bps'), isNotNull);
    expect(fixtures.where((x) => x.event == 16).every((x) => !x.started), isTrue);
  });

  test('Live event parses elements and explain blocks', () {
    final live = loadLive();
    expect(live.elements, isNotEmpty);
    final played = live.elements.values.where((e) => e.minutes > 0).first;
    expect(played.explain, isNotEmpty);
    expect(played.fixtureIds, isNotEmpty);
  });

  test('Entry parses manager, ranks and leagues', () {
    final e = Entry.fromJson(fixtureJson('entry.json')! as Map<String, dynamic>);
    expect(e.id, 1234567);
    expect(e.managerName, 'Test Manager');
    expect(e.initials, 'TM');
    expect(e.overallPoints, greaterThan(0));
    expect(e.overallRank, isNotNull);
    expect(e.classicLeagues, isNotEmpty);
    expect(e.value, greaterThan(900));
  });

  test('Entry history computes best/worst and totals', () {
    final h = EntryHistory.fromJson(fixtureJson('entry_history.json')! as Map<String, dynamic>);
    expect(h.current, isNotEmpty);
    expect(h.best!.points, greaterThanOrEqualTo(h.worst!.points));
    expect(h.averagePoints, greaterThan(0));
    expect(h.totalHits, h.current.fold<int>(0, (s, e) => s + e.transfersCost));
  });

  test('Picks parse with captain and bench order', () {
    final p = loadPicks();
    expect(p.picks, hasLength(15));
    expect(p.captain, isNotNull);
    expect(p.viceCaptain, isNotNull);
    expect(p.picks.map((e) => e.position).toList(), List.generate(15, (i) => i + 1));
    expect(p.history, isNotNull);
  });

  test('Transfers history parses', () {
    final list = (fixtureJson('transfers.json')! as List)
        .map((e) => TransferRecord.fromJson(e as Map<String, dynamic>))
        .toList();
    expect(list, isNotEmpty);
    expect(list.first.elementIn, isNot(list.first.elementOut));
  });

  test('Element summary parses fixtures and history', () {
    final s = ElementSummary.fromJson(fixtureJson('element_summary.json')! as Map<String, dynamic>);
    expect(s.fixtures, isNotEmpty);
    expect(s.history, isNotEmpty);
  });

  test('Classic standings parse', () {
    final page = StandingsPage.fromJson(fixtureJson('classic_standings.json')! as Map<String, dynamic>);
    expect(page.league.id, 314);
    expect(page.rows, isNotEmpty);
    expect(page.rows.first.rank, 1);
    expect(page.hasNext, isTrue);
  });

  test('Lenient parsing tolerates missing fields', () {
    final e = LiveElement.fromJson(const {'id': 7});
    expect(e.id, 7);
    expect(e.totalPoints, 0);
    expect(e.explain, isEmpty);
  });
}
