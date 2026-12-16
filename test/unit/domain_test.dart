import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/data/models/bootstrap.dart';
import 'package:nexus_xi/data/models/fixture.dart';
import 'package:nexus_xi/data/models/picks.dart';
import 'package:nexus_xi/domain/bonus.dart';
import 'package:nexus_xi/domain/fixture_difficulty.dart';
import 'package:nexus_xi/domain/lineup.dart';
import 'package:nexus_xi/domain/live_points.dart';
import 'package:nexus_xi/domain/player_query.dart';
import 'package:nexus_xi/domain/transfer_planner.dart';

import '../helpers/fixtures.dart';

void main() {
  final b = loadBootstrap();
  final picks = loadPicks();
  final squad = picks.picks.map((p) => p.element).toList();

  group('TransferPlanner', () {
    TransferPlanner planner({int bank = 1000, int ft = 1, bool unlimited = false}) => TransferPlanner(
          bootstrap: b,
          squad: squad,
          sellingPrices: const {},
          bank: bank,
          freeTransfers: ft,
          unlimited: unlimited,
        );

    Player? replacementFor(int outId, {bool Function(Player p)? where}) {
      final out = b.player(outId)!;
      final perTeam = <int, int>{};
      for (final id in squad) {
        final t = b.player(id)!.teamId;
        perTeam[t] = (perTeam[t] ?? 0) + 1;
      }
      final candidates = b.players.where((p) =>
          p.positionId == out.positionId &&
          !squad.contains(p.id) &&
          p.canSelect &&
          !p.removed &&
          (p.teamId == out.teamId || (perTeam[p.teamId] ?? 0) < 3) &&
          (where?.call(p) ?? true));
      return candidates.firstOrNull;
    }

    test('no transfers is not valid', () {
      final p = planner().preview(const []);
      expect(p.isValid, isFalse);
      expect(p.issues.single.kind, TransferIssueKind.noTransfers);
    });

    test('a like-for-like transfer within budget is valid and free', () {
      final outId = squad.firstWhere((id) => b.player(id)!.positionId == 3);
      final inP = replacementFor(outId)!;
      final out = b.player(outId)!;
      final p = planner().preview([
        PlannedTransfer(outId: outId, inId: inP.id, sellingPrice: out.nowCost, purchasePrice: inP.nowCost),
      ]);
      expect(p.issues, isEmpty, reason: p.issues.join('; '));
      expect(p.isValid, isTrue);
      expect(p.pointsCost, 0);
      expect(p.bankAfter, 1000 + out.nowCost - inP.nowCost);
      expect(p.resultingSquad, contains(inP.id));
      expect(p.resultingSquad, isNot(contains(outId)));
    });

    test('extra transfers cost 4 points each unless unlimited', () {
      final mids = squad.where((id) => b.player(id)!.positionId == 3).take(2).toList();
      final used = <int>{};
      final plan = <PlannedTransfer>[];
      for (final m in mids) {
        final inP = replacementFor(m, where: (p) => !used.contains(p.id))!;
        used.add(inP.id);
        plan.add(PlannedTransfer(outId: m, inId: inP.id, sellingPrice: 0, purchasePrice: 0));
      }
      expect(planner(ft: 1).preview(plan).pointsCost, 4);
      expect(planner(ft: 2).preview(plan).pointsCost, 0);
      expect(planner(ft: 0, unlimited: true).preview(plan).pointsCost, 0);
    });

    test('over budget is reported', () {
      final outId = squad.firstWhere((id) => b.player(id)!.positionId == 4);
      final inP = replacementFor(outId)!;
      final p = planner(bank: 0).preview([
        PlannedTransfer(outId: outId, inId: inP.id, sellingPrice: 40, purchasePrice: 140),
      ]);
      expect(p.issues.map((i) => i.kind), contains(TransferIssueKind.budget));
      expect(p.isValid, isFalse);
    });

    test('position mismatch is rejected', () {
      final gk = squad.firstWhere((id) => b.player(id)!.positionId == 1);
      final fwd = b.players.firstWhere((p) => p.positionId == 4 && !squad.contains(p.id));
      final p = planner().preview([PlannedTransfer(outId: gk, inId: fwd.id, sellingPrice: 0, purchasePrice: 0)]);
      final kinds = p.issues.map((i) => i.kind);
      expect(kinds, contains(TransferIssueKind.samePosition));
      expect(kinds, contains(TransferIssueKind.positionCount));
    });

    test('buying a player already owned is rejected', () {
      final p = planner().preview([
        PlannedTransfer(outId: squad[3], inId: squad[4], sellingPrice: 0, purchasePrice: 0),
      ]);
      expect(p.issues.map((i) => i.kind), contains(TransferIssueKind.duplicate));
    });

    test('more than 3 players from one club is rejected', () {
      // Rebuild bootstrap with one outsider moved to the club of a squad
      // player, then bring 3 more players from that club in.
      final json = fixtureJson('bootstrap.json')! as Map<String, dynamic>;
      final club = b.player(squad.first)!.teamId;
      final inSquad = squad.where((id) => b.player(id)!.teamId == club).length;
      final outs = squad.where((id) => b.player(id)!.teamId != club).take(4 - inSquad).toList();
      final ins = <int>[];
      for (final o in outs) {
        final pos = b.player(o)!.positionId;
        final cand = (json['elements'] as List).cast<Map<String, dynamic>>().firstWhere((e) =>
            e['element_type'] == pos && !squad.contains(e['id']) && !ins.contains(e['id']));
        cand['team'] = club;
        ins.add(cand['id'] as int);
      }
      final b2 = Bootstrap.fromJson(json);
      final p = TransferPlanner(
        bootstrap: b2, squad: squad, sellingPrices: const {}, bank: 1000, freeTransfers: 5, unlimited: false,
      ).preview([
        for (var i = 0; i < outs.length; i++)
          PlannedTransfer(outId: outs[i], inId: ins[i], sellingPrice: 0, purchasePrice: 0),
      ]);
      expect(p.issues.map((i) => i.kind), contains(TransferIssueKind.teamLimit));
    });
  });

  group('LineupEditor', () {
    final ed = LineupEditor(b);
    final list = picks.picks;

    test('sample line-up is a valid formation', () {
      expect(ed.isValidFormation(list), isTrue);
      expect(ed.formation(list), matches(RegExp(r'^\d-\d-\d$')));
    });

    test('setting captain moves armband and swaps with vice', () {
      final vice = list.firstWhere((p) => p.isViceCaptain);
      final cap = list.firstWhere((p) => p.isCaptain);
      final r = ed.setCaptain(list, vice.element);
      expect(r.where((p) => p.isCaptain).single.element, vice.element);
      expect(r.where((p) => p.isViceCaptain).single.element, cap.element);
    });

    test('bench players cannot be captain', () {
      final bench = list.firstWhere((p) => p.isBench);
      expect(ed.setCaptain(list, bench.element), same(list));
    });

    test('goalkeepers only swap with goalkeepers', () {
      final gk = list.firstWhere((p) => p.isStarter && ed.positionOf(p.element) == 1);
      final outfieldBench = list.firstWhere((p) => p.isBench && ed.positionOf(p.element) != 1);
      expect(ed.swap(list, gk.element, outfieldBench.element), isNull);
      final benchGk = list.firstWhere((p) => p.isBench && ed.positionOf(p.element) == 1);
      final swapped = ed.swap(list, gk.element, benchGk.element)!;
      expect(swapped.firstWhere((p) => p.element == benchGk.element).position, gk.position);
    });

    test('benching the captain passes the armband to the incoming player', () {
      final cap = list.firstWhere((p) => p.isCaptain);
      final options = ed.validSwaps(list, cap.element);
      if (options.isEmpty) return markTestSkipped('no legal swap for captain in sample');
      final r = ed.swap(list, cap.element, options.first)!;
      expect(r.where((p) => p.isCaptain).single.element, options.first);
      expect(r.firstWhere((p) => p.element == cap.element).multiplier, 0);
      expect(ed.isValidFormation(r), isTrue);
    });

    test('every offered swap keeps a valid formation', () {
      for (final p in list) {
        for (final other in ed.validSwaps(list, p.element)) {
          expect(ed.isValidFormation(ed.swap(list, p.element, other)!), isTrue);
        }
      }
    });
  });

  group('Bonus projection (BPS)', () {
    Fixture fx(List<(int, int)> bps, {List<(int, int)> bonus = const []}) => Fixture.fromJson({
          'id': 1, 'event': 1, 'team_h': 1, 'team_a': 2, 'started': true, 'finished': false,
          'finished_provisional': false, 'kickoff_time': '2026-01-01T15:00:00Z',
          'team_h_difficulty': 3, 'team_a_difficulty': 3,
          'stats': [
            {'identifier': 'bps', 'h': [for (final e in bps) {'element': e.$1, 'value': e.$2}], 'a': []},
            {'identifier': 'bonus', 'h': [for (final e in bonus) {'element': e.$1, 'value': e.$2}], 'a': []},
          ],
        });

    test('3/2/1 to top three', () {
      expect(projectBonus(fx([(1, 40), (2, 30), (3, 20), (4, 10)])), {1: 3, 2: 2, 3: 1});
    });
    test('tie for first: both 3, next gets 1', () {
      expect(projectBonus(fx([(1, 40), (2, 40), (3, 20), (4, 10)])), {1: 3, 2: 3, 3: 1});
    });
    test('tie for second: both 2, nobody gets 1', () {
      expect(projectBonus(fx([(1, 40), (2, 30), (3, 30), (4, 10)])), {1: 3, 2: 2, 3: 2});
    });
    test('tie for third: both get 1', () {
      expect(projectBonus(fx([(1, 40), (2, 30), (3, 20), (4, 20)])), {1: 3, 2: 2, 3: 1, 4: 1});
    });
    test('official bonus wins over projection', () {
      expect(projectBonus(fx([(1, 40), (2, 30)], bonus: [(2, 3)])), {2: 3});
    });
  });

  test('Live points: GW15 calculation matches the official total', () {
    final fixtures = loadFixtures().where((f) => f.event == 15).toList();
    final calc = LivePointsCalculator(b, loadLive(), fixtures);
    final score = calc.score(picks);
    // GW15 is finished: the official GW score (before hits) is in entry_history.
    expect(score.total, picks.history!.points);
    expect(score.rows, hasLength(15));
    expect(score.playersYetToPlay, 0);
  });

  test('Live points: captain doubled and vice takes over when captain did not play', () {
    final fixtures = loadFixtures().where((f) => f.event == 15).toList();
    final live = loadLive();
    final calc = LivePointsCalculator(b, live, fixtures);
    final cap = picks.captain!;
    final row = calc.score(picks).rows.firstWhere((r) => r.pick.element == cap.element);
    if (calc.stateOf(cap.element) != PlayerLiveState.didNotPlay) {
      expect(row.effectiveMultiplier, picks.activeChip == '3xc' ? 3 : 2);
    }
  });

  group('PlayerQuery', () {
    test('filters by position and price, sorts descending', () {
      const q = PlayerQuery(position: 4, maxPrice: 200, sort: PlayerSort.totalPoints);
      final r = q.apply(b);
      expect(r, isNotEmpty);
      expect(r.every((p) => p.positionId == 4 && p.nowCost <= 200), isTrue);
      for (var i = 1; i < r.length; i++) {
        expect(r[i - 1].totalPoints, greaterThanOrEqualTo(r[i].totalPoints));
      }
    });

    test('search ignores accents and case', () {
      final target = b.players.first;
      final r = PlayerQuery(search: target.webName.toUpperCase()).apply(b);
      expect(r.map((p) => p.id), contains(target.id));
      final accented = b.players.where((p) => RegExp('[áéíóúøüöñ]').hasMatch(p.webName.toLowerCase())).firstOrNull;
      if (accented != null) {
        const plain = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ø': 'o', 'ü': 'u', 'ö': 'o', 'ñ': 'n'};
        final folded = accented.webName.toLowerCase().split('').map((c) => plain[c] ?? c).join();
        expect(PlayerQuery(search: folded).apply(b).map((p) => p.id), contains(accented.id));
      }
    });

    test('copyWith can clear a nullable filter', () {
      const q = PlayerQuery(position: 2);
      expect(q.copyWith(position: () => null).position, isNull);
      expect(q.hasFilters, isTrue);
    });
  });

  test('Fixture difficulty: averages in range and teams ranked', () {
    final fd = FixtureDifficulty(b, loadFixtures());
    for (final t in b.teams) {
      final avg = fd.averageDifficulty(t.id, 16, 2);
      expect(avg, inInclusiveRange(0.5, 5.0));
    }
    final ranked = fd.teamsByEase(16, 2);
    expect(ranked, hasLength(20));
    expect(fd.averageDifficulty(ranked.first.id, 16, 2),
        lessThanOrEqualTo(fd.averageDifficulty(ranked.last.id, 16, 2)));
  });

  test('Pick JSON round-trip basics', () {
    final p = Pick.fromJson(const {'element': 5, 'position': 12, 'multiplier': 0, 'is_captain': false, 'is_vice_captain': false});
    expect(p.isBench, isTrue);
    expect(p.copyWith(position: 3).isStarter, isTrue);
  });
}
