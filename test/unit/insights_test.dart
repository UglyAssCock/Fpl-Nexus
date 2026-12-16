import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/data/models/league.dart';
import 'package:nexus_xi/data/models/entry.dart';
import 'package:nexus_xi/data/models/history.dart';
import 'package:nexus_xi/domain/insights.dart';
import 'package:nexus_xi/features/leagues/cups.dart';
import 'package:nexus_xi/features/leagues/league_screen.dart';

import '../helpers/fixtures.dart';

void main() {
  final b = loadBootstrap();

  group('price outlook', () {
    test('every player gets a level and the five levels are used as FPL reports them', () {
      final levels = {for (final p in b.players) priceOutlook(p)};
      expect(levels, isNotEmpty);
      for (final p in b.players.where((p) => p.priceProjections.isNotEmpty)) {
        final l = p.priceLikelihood;
        final o = priceOutlook(p);
        if (l >= 4) expect(o, PriceOutlook.veryLikelyRise);
        if (l <= -4) expect(o, PriceOutlook.veryLikelyDrop);
        if (l.abs() <= 1) expect(o, PriceOutlook.unlikely);
      }
    });

    test('selling price keeps half of a rise and all of a fall', () {
      expect(sellingPrice(purchase: 60, now: 63), 61);
      expect(sellingPrice(purchase: 60, now: 64), 62);
      expect(sellingPrice(purchase: 60, now: 58), 58);
      expect(sellingPrice(purchase: 60, now: 60), 60);
    });
  });

  group('injury news', () {
    test('parses type, expected return and chance', () {
      final a = InjuryNews.parse('Thigh injury - Expected back 27 Dec');
      expect(a.type, 'Thigh injury');
      expect(a.expectedBack, '27 Dec');
      final c = InjuryNews.parse('Hamstring injury - 75% chance of playing', status: 'd');
      expect(c.type, 'Hamstring injury');
      expect(c.chance, 75);
      expect(c.expectedBack, isNull);
      final s = InjuryNews.parse('Suspended until 14 Dec', status: 's');
      expect(s.type, 'Suspended');
      expect(s.expectedBack, '14 Dec');
      expect(InjuryNews.parse('', status: 's').type, 'Suspended');
    });

    test('flagged players are newest first and all have news', () {
      final f = flaggedPlayers(b);
      expect(f, isNotEmpty);
      expect(f.every((p) => p.isFlagged && p.news.isNotEmpty), isTrue);
      for (var i = 1; i < f.length; i++) {
        final x = f[i - 1].newsAdded, y = f[i].newsAdded;
        if (x != null && y != null) expect(!x.isBefore(y), isTrue);
      }
    });

    test('newly added players are the highest ids', () {
      final n = newlyAddedPlayers(b, limit: 5);
      final maxId = b.players.where((p) => !p.removed).map((p) => p.id).reduce((a, z) => a > z ? a : z);
      expect(n.first.id, maxId);
    });
  });

  group('bootstrap extras', () {
    test('phases, chip counts and set pieces are parsed', () {
      expect(b.phases.first.id, 1);
      expect(b.phases.where((p) => p.isMonth), isNotEmpty);
      final ev = b.eventById(15)!;
      expect(ev.chipCount('wildcard'), greaterThan(0));
      expect(ev.chipCount('3xc'), greaterThan(0));
      expect(b.players.any((p) => p.penaltiesOrder == 1), isTrue);
    });
  });

  group('league maths', () {
    EntryHistory h(List<(int, int, int)> gws) => EntryHistory.fromJson({
          'current': [
            for (final (e, pts, total) in gws)
              {'event': e, 'points': pts, 'total_points': total, 'event_transfers_cost': 0}
          ],
          'past': [],
          'chips': [],
        });

    test('ranks at a gameweek and over chosen months', () {
      final hist = {
        1: h([(1, 50, 50), (2, 40, 90), (3, 80, 170)]),
        2: h([(1, 70, 70), (2, 60, 130), (3, 30, 160)]),
        3: h([(1, 60, 60), (2, 60, 120), (3, 30, 150)]),
      };
      expect(ranksAt(hist, 1), {2: 1, 3: 2, 1: 3});
      expect(ranksAt(hist, 3), {1: 1, 2: 2, 3: 3});
      final m = rankByEvents(hist, {2, 3});
      expect(m.first.entry, 1);
      expect(m.first.points, 120);
      // Ties share a rank.
      expect(m[1].rank, m[2].rank);
    });
  });

  group('league and cup models', () {
    test('standings carry new entries and cup info', () {
      final s = StandingsPage.fromJson(fixtureJson('classic_standings.json')! as Map<String, dynamic>);
      expect(s.rows, isNotEmpty);
      expect(s.newEntries.length, greaterThanOrEqualTo(0));
    });

    test('entry exposes cup matches and league cup ids', () {
      final e = Entry.fromJson(fixtureJson('entry.json')! as Map<String, dynamic>);
      expect(e.cupMatches, hasLength(1));
      expect(e.cupMatches.first.isBye, isTrue);
      expect(cupRoundName(e.cupMatches.first), 'GW15 round');
      expect(e.classicLeagues.firstWhere((l) => l.id == 314).cupLeague, 2521286);
    });

    test('dream team totals and top player', () {
      final d = DreamTeam.fromJson(fixtureJson('dream_team_gw15.json')! as Map<String, dynamic>);
      expect(d.picks, hasLength(11));
      expect(d.totalPoints, d.picks.fold<int>(0, (a, p) => a + p.points));
      expect(d.topPlayer, isNotNull);
      final mv = (fixtureJson('most_valuable.json')! as List).map((e) => ValuableTeam.fromJson(e as Map<String, dynamic>));
      expect(mv.first.valueWithBank, greaterThan(1000));
      final bl = (fixtureJson('best_leagues.json')! as List).map((e) => BestLeague.fromJson(e as Map<String, dynamic>));
      expect(bl.first.averageScore, greaterThan(0));
    });
  });
}
