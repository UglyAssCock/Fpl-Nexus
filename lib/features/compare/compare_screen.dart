import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_providers.dart';
import '../../ads/reward_gate.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/fixture_difficulty.dart';
import '../../domain/player_query.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/states.dart';
import '../players/player_picker.dart';

class CompareScreen extends ConsumerStatefulWidget {
  const CompareScreen({super.key, this.initialIds = const []});
  final List<int> initialIds;

  static const baseSlots = 3;
  static const rewardedSlots = 5;

  @override
  ConsumerState<CompareScreen> createState() => _CompareScreenState();
}

class _CompareScreenState extends ConsumerState<CompareScreen> {
  late final List<int> _ids = widget.initialIds.take(CompareScreen.rewardedSlots).toList();

  int get _maxSlots => ref.watch(rewardProvider).isUnlocked(RewardFeature.extraCompareSlots)
      ? CompareScreen.rewardedSlots
      : CompareScreen.baseSlots;

  Future<void> _add(Bootstrap b, List<Fixture>? fixtures) async {
    if (_ids.length >= _maxSlots) {
      if (_maxSlots < CompareScreen.rewardedSlots) {
        await offerReward(context, ref, RewardFeature.extraCompareSlots);
      }
      return;
    }
    final first = _ids.isEmpty ? null : b.player(_ids.first);
    final p = await pickPlayer(
      context,
      bootstrap: b,
      fixtures: fixtures,
      exclude: _ids.toSet(),
      title: 'Add to comparison',
      initial: first == null ? const PlayerQuery() : PlayerQuery(position: first.positionId),
    );
    if (p != null) setState(() => _ids.add(p.id));
  }

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootstrapProvider);
    final fixtures = ref.watch(fixturesProvider).value?.data;
    return Scaffold(
      appBar: AppBar(title: const Text('Compare players')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) {
          final players = _ids.map(b.data.player).whereType<Player>().toList();
          final slots = _maxSlots;
          return ListView(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
            children: [
              _Header(
                bootstrap: b.data,
                players: players,
                slots: slots,
                onAdd: () => _add(b.data, fixtures),
                onRemove: (id) => setState(() => _ids.remove(id)),
              ),
              if (players.length < 2)
                const Padding(
                  padding: EdgeInsets.only(top: Gap.xl),
                  child: EmptyView(
                    icon: Icons.compare_arrows_rounded,
                    title: 'Add at least two players',
                    message: 'Pick players to compare points, form, price, expected stats and fixtures side by side.',
                  ),
                )
              else ...[
                const SectionHeader('Profile', subtitle: 'Normalised against every player in the game'),
                AppCard(
                  child: Column(children: [
                    ComparisonRadar(
                      axes: const ['Points', 'Form', 'xG', 'xA', 'ICT', 'Value'],
                      sets: [for (final p in players) _radar(b.data, p)],
                      colors: comparisonColors(context),
                    ),
                    const DataSourceNote(text: 'Radar values are calculated (calc) relative to the best player in the game for each metric.'),
                  ]),
                ),
                const SectionHeader('Head to head', subtitle: 'Best value in each row is highlighted'),
                _StatTable(bootstrap: b.data, players: players),
                const SectionHeader('Upcoming fixtures'),
                if (fixtures != null) _FixturesTable(bootstrap: b.data, players: players, fixtures: fixtures),
                const SectionHeader('Recent gameweek points'),
                _RecentPoints(players: players),
              ],
            ],
          );
        },
      ),
    );
  }

  List<double> _radar(Bootstrap b, Player p) {
    double maxOf(num Function(Player) f) =>
        b.players.map((e) => f(e).toDouble()).fold(0.0001, math.max);
    return [
      p.totalPoints / maxOf((e) => e.totalPoints),
      p.form / maxOf((e) => e.form),
      p.expectedGoals / maxOf((e) => e.expectedGoals),
      p.expectedAssists / maxOf((e) => e.expectedAssists),
      p.ictIndex / maxOf((e) => e.ictIndex),
      p.pointsPerMillion / maxOf((e) => e.pointsPerMillion),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.bootstrap,
    required this.players,
    required this.slots,
    required this.onAdd,
    required this.onRemove,
  });

  final Bootstrap bootstrap;
  final List<Player> players;
  final int slots;
  final VoidCallback onAdd;
  final ValueChanged<int> onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = comparisonColors(context);
    final c = AppColors.of(context);
    return SizedBox(
      height: 150,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (var i = 0; i < players.length; i++)
            Padding(
              padding: const EdgeInsets.only(right: Gap.s),
              child: SizedBox(
                width: 112,
                child: AppCard(
                  padding: const EdgeInsets.all(Gap.s),
                  borderColor: colors[i % colors.length],
                  onTap: () => context.push('/player/${players[i].id}'),
                  child: Stack(children: [
                    Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Shirt(
                          teamShort: bootstrap.teamShort(players[i].teamId),
                          goalkeeper: players[i].positionId == 1,
                          size: 44),
                      const SizedBox(height: 6),
                      Text(players[i].webName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                      Text('${bootstrap.teamShort(players[i].teamId)} · ${Fmt.price(players[i].nowCost)}',
                          style: TextStyle(fontSize: 11.5, color: c.muted)),
                    ]),
                    Positioned(
                      right: -8,
                      top: -8,
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => onRemove(players[i].id),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          SizedBox(
            width: 112,
            child: AppCard(
              onTap: onAdd,
              padding: const EdgeInsets.all(Gap.s),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(players.length >= slots ? Icons.lock_open_rounded : Icons.add_circle_outline_rounded,
                    color: Theme.of(context).colorScheme.primary, size: 32),
                const SizedBox(height: 6),
                Text(players.length >= slots ? 'More slots' : 'Add player',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                Text('${players.length}/$slots',
                    style: TextStyle(fontSize: 11.5, color: c.muted)),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTable extends StatelessWidget {
  const _StatTable({required this.bootstrap, required this.players});
  final Bootstrap bootstrap;
  final List<Player> players;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final rows = <(String, num Function(Player), String Function(Player), bool higherBetter, bool calc)>[
      ('Total points', (p) => p.totalPoints, (p) => '${p.totalPoints}', true, false),
      ('Form', (p) => p.form, (p) => Fmt.dec(p.form), true, false),
      ('Price', (p) => p.nowCost, (p) => Fmt.price(p.nowCost), false, false),
      ('Selected by', (p) => p.selectedByPercent, (p) => Fmt.pct(p.selectedByPercent), true, false),
      ('Minutes', (p) => p.minutes, (p) => Fmt.number(p.minutes), true, false),
      ('Goals', (p) => p.goals, (p) => '${p.goals}', true, false),
      ('Assists', (p) => p.assists, (p) => '${p.assists}', true, false),
      ('Clean sheets', (p) => p.cleanSheets, (p) => '${p.cleanSheets}', true, false),
      ('xG', (p) => p.expectedGoals, (p) => Fmt.dec(p.expectedGoals, digits: 2), true, false),
      ('xA', (p) => p.expectedAssists, (p) => Fmt.dec(p.expectedAssists, digits: 2), true, false),
      ('Bonus', (p) => p.bonus, (p) => '${p.bonus}', true, false),
      ('ICT index', (p) => p.ictIndex, (p) => Fmt.dec(p.ictIndex), true, false),
      ('Pts per £1m', (p) => p.pointsPerMillion, (p) => Fmt.dec(p.pointsPerMillion), true, true),
      ('xGI per 90', (p) => p.xgiPer90, (p) => Fmt.dec(p.xgiPer90, digits: 2), true, true),
    ];
    final colors = comparisonColors(context);
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: Gap.s),
      child: Column(children: [
        for (final r in rows)
          Builder(builder: (context) {
            final values = players.map(r.$2).toList();
            final best = r.$4 ? values.reduce(math.max) : values.reduce(math.min);
            final allEqual = values.toSet().length == 1;
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 7),
              child: Row(children: [
                SizedBox(
                  width: 96,
                  child: Row(children: [
                    Flexible(
                      child: Text(r.$1,
                          style: TextStyle(fontSize: 12.5, color: c.muted, fontWeight: FontWeight.w600)),
                    ),
                    if (r.$5) ...[const SizedBox(width: 3), const CalcMark()],
                  ]),
                ),
                for (var i = 0; i < players.length; i++)
                  Expanded(
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                        decoration: BoxDecoration(
                          color: !allEqual && values[i] == best
                              ? colors[i % colors.length].withValues(alpha: 0.18)
                              : null,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(r.$3(players[i]),
                            style: TextStyle(
                              fontWeight: !allEqual && values[i] == best ? FontWeight.w900 : FontWeight.w600,
                              fontSize: 13,
                            )),
                      ),
                    ),
                  ),
              ]),
            );
          }),
      ]),
    );
  }
}

class _FixturesTable extends StatelessWidget {
  const _FixturesTable({required this.bootstrap, required this.players, required this.fixtures});
  final Bootstrap bootstrap;
  final List<Player> players;
  final List<Fixture> fixtures;

  @override
  Widget build(BuildContext context) {
    final fd = FixtureDifficulty(bootstrap, fixtures);
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Column(children: [
        for (final p in players)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(children: [
              SizedBox(
                width: 84,
                child: Text(p.webName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
              ),
              for (final f in fd.upcomingForTeam(p.teamId, limit: 5))
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: FdrChip(
                      label: '${bootstrap.teamShort(f.opponent)}${f.isHome ? '' : ''}',
                      difficulty: f.difficulty,
                      dense: true,
                    ),
                  ),
                ),
            ]),
          ),
      ]),
    );
  }
}

class _RecentPoints extends ConsumerWidget {
  const _RecentPoints({required this.players});
  final List<Player> players;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = comparisonColors(context);
    final summaries = [for (final p in players) ref.watch(elementSummaryProvider(p.id))];
    if (summaries.any((s) => s.isLoading && !s.hasValue)) {
      return const Shimmering(child: SkeletonBox(height: 200, radius: Gap.radius));
    }
    final series = <ChartSeries>[];
    for (var i = 0; i < players.length; i++) {
      final h = summaries[i].value?.data.history ?? const [];
      final last = h.length > 8 ? h.sublist(h.length - 8) : h;
      // Sum double-gameweek rows per round.
      final byRound = <int, int>{};
      for (final r in last) {
        byRound[r.round] = (byRound[r.round] ?? 0) + r.totalPoints;
      }
      series.add(ChartSeries(
        players[i].webName,
        [for (final e in byRound.entries) (e.key.toDouble(), e.value.toDouble())],
        colors[i % colors.length],
      ));
    }
    return AppCard(
      padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.m),
      child: Column(children: [
        TrendChart(series: series, height: 200),
        const SizedBox(height: Gap.s),
        Wrap(spacing: Gap.l, runSpacing: 4, children: [
          for (var i = 0; i < players.length; i++)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(color: colors[i % colors.length], shape: BoxShape.circle)),
              const SizedBox(width: 5),
              Text(players[i].webName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ]),
        ]),
      ]),
    );
  }
}
