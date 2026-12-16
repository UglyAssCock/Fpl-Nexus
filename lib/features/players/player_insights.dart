import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/element_summary.dart';
import '../../domain/fixture_difficulty.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/official_images.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/team_style.dart';

// ======================================================= performance explorer

/// A per-gameweek metric that can be charted.
class GwMetric {
  const GwMetric(this.key, this.label, this.read, {this.decimals = 0, this.summable = true});
  final String key;
  final String label;
  final double Function(PlayerGwStat s) read;
  final int decimals;

  /// Whether a season total makes sense (points yes, price no).
  final bool summable;

  static final all = <GwMetric>[
    GwMetric('pts', 'Points', (s) => s.totalPoints.toDouble()),
    GwMetric('min', 'Minutes', (s) => s.minutes.toDouble()),
    GwMetric('bps', 'BPS', (s) => s.bps.toDouble()),
    GwMetric('xg', 'xG', (s) => s.expectedGoals, decimals: 2),
    GwMetric('xa', 'xA', (s) => s.expectedAssists, decimals: 2),
    GwMetric('xgi', 'xGI', (s) => s.expectedGoalInvolvements, decimals: 2),
    GwMetric('ict', 'ICT', (s) => s.ictIndex, decimals: 1),
    GwMetric('dc', 'Def. contrib.', (s) => s.defensiveContribution.toDouble()),
    GwMetric('price', 'Price', (s) => s.value / 10, decimals: 1, summable: false),
    GwMetric('own', 'Owners', (s) => s.selected.toDouble(), summable: false),
    GwMetric('net', 'Net transfers', (s) => s.transfersBalance.toDouble()),
  ];
}

enum _Range { last5, last10, season }

/// Interactive chart of a player's gameweek history: choose a metric and a
/// range, tap a bar to see that gameweek's full breakdown.
class PerformanceExplorer extends StatefulWidget {
  const PerformanceExplorer({super.key, required this.bootstrap, required this.history});
  final Bootstrap bootstrap;
  final List<PlayerGwStat> history;

  @override
  State<PerformanceExplorer> createState() => _PerformanceExplorerState();
}

class _PerformanceExplorerState extends State<PerformanceExplorer> {
  GwMetric _metric = GwMetric.all.first;
  _Range _range = _Range.last10;
  int? _selected; // index into the visible window

  List<PlayerGwStat> get _window {
    final h = widget.history;
    final n = switch (_range) {
      _Range.last5 => 5,
      _Range.last10 => 10,
      _Range.season => h.length,
    };
    return h.length > n ? h.sublist(h.length - n) : h;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final data = _window;
    final values = [for (final s in data) _metric.read(s)];
    final sel = _selected == null || _selected! >= data.length ? data.length - 1 : _selected!;
    final total = values.fold<double>(0, (a, b) => a + b);
    final avg = values.isEmpty ? 0.0 : total / values.length;
    final best = values.isEmpty ? 0.0 : values.reduce(math.max);
    String f(double v) => v.abs() >= 10000 ? Fmt.compact(v) : v.toStringAsFixed(_metric.decimals);

    return AppCard(
      key: const Key('performance_explorer'),
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.m, Gap.m, Gap.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: GwMetric.all.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (_, i) {
              final m = GwMetric.all[i];
              return ChoiceChip(
                key: Key('metric_${m.key}'),
                label: Text(m.label),
                selected: m.key == _metric.key,
                visualDensity: VisualDensity.compact,
                onSelected: (_) => setState(() => _metric = m),
              );
            },
          ),
        ),
        const SizedBox(height: Gap.s),
        SegmentedButton<_Range>(
          key: const Key('range_selector'),
          showSelectedIcon: false,
          style: const ButtonStyle(visualDensity: VisualDensity.compact),
          segments: const [
            ButtonSegment(value: _Range.last5, label: Text('Last 5')),
            ButtonSegment(value: _Range.last10, label: Text('Last 10')),
            ButtonSegment(value: _Range.season, label: Text('Season')),
          ],
          selected: {_range},
          onSelectionChanged: (s) => setState(() {
            _range = s.first;
            _selected = null;
          }),
        ),
        const SizedBox(height: Gap.m),
        Row(children: [
          Expanded(
            child: StatTile(
              label: _metric.summable ? 'Total' : 'Latest',
              value: f(_metric.summable ? total : (values.isEmpty ? 0 : values.last)),
            ),
          ),
          Expanded(child: StatTile(label: 'Average', value: avg.toStringAsFixed(math.max(1, _metric.decimals)))),
          Expanded(child: StatTile(label: 'Best', value: f(best))),
        ]),
        const SizedBox(height: Gap.m),
        BarSeriesChart(
          key: ValueKey('chart_${_metric.key}_${_range.name}'),
          values: [for (var i = 0; i < data.length; i++) (data[i].round, values[i])],
          highlight: data.isEmpty ? null : data[sel].round,
          average: values.length > 1 ? avg : null,
          decimals: _metric.decimals,
          onBarTap: (i) => setState(() => _selected = i),
        ),
        const SizedBox(height: 4),
        Text('Tap a bar to see that gameweek. Dashed line: average.',
            style: TextStyle(fontSize: 11, color: c.muted)),
        if (data.isNotEmpty) ...[
          const SizedBox(height: Gap.m),
          Container(
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(Gap.radiusS),
            ),
            padding: const EdgeInsets.all(Gap.m),
            child: GwBreakdown(bootstrap: widget.bootstrap, stat: data[sel]),
          ),
        ],
      ]),
    );
  }
}

/// Full official breakdown of one fixture for a player.
class GwBreakdown extends StatelessWidget {
  const GwBreakdown({super.key, required this.bootstrap, required this.stat});
  final Bootstrap bootstrap;
  final PlayerGwStat stat;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final s = stat;
    final res = s.result;
    final resColor = res == 'W' ? c.success : res == 'L' ? c.danger : c.muted;
    final items = <(String, String)>[
      ('Minutes', '${s.minutes}'),
      ('Goals', '${s.goals}'),
      ('Assists', '${s.assists}'),
      ('Clean sheet', s.cleanSheets > 0 ? 'Yes' : 'No'),
      ('Bonus', '${s.bonus}'),
      ('BPS', '${s.bps}'),
      ('xG', s.expectedGoals.toStringAsFixed(2)),
      ('xA', s.expectedAssists.toStringAsFixed(2)),
      ('ICT', s.ictIndex.toStringAsFixed(1)),
      ('Conceded', '${s.goalsConceded}'),
      if (s.saves > 0) ('Saves', '${s.saves}'),
      ('Def. contrib.', '${s.defensiveContribution}'),
      if (s.yellowCards + s.redCards > 0) ('Cards', '${s.yellowCards}Y ${s.redCards}R'),
      ('Price', Fmt.price(s.value)),
      ('Owners', Fmt.compact(s.selected)),
      ('Net transfers', Fmt.compact(s.transfersBalance)),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Text('GW${s.round}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
        const SizedBox(width: Gap.s),
        TeamBadge(bootstrap.teamShort(s.opponent), size: 22),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            '${bootstrap.team(s.opponent)?.name ?? '—'} (${s.wasHome ? 'H' : 'A'})',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        if (res != null)
          Pill('$res ${s.scoreline}',
              dense: true, color: resColor.withValues(alpha: 0.16), textColor: resColor),
      ]),
      const SizedBox(height: Gap.s),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('${s.totalPoints}',
            style: Theme.of(context).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.w900)),
        const SizedBox(width: 6),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text('points', style: TextStyle(color: c.muted)),
        ),
      ]),
      const SizedBox(height: Gap.s),
      LayoutBuilder(builder: (context, box) {
        final w = (box.maxWidth - 2 * Gap.s) / 3;
        return Wrap(spacing: Gap.s, runSpacing: Gap.s, children: [
          for (final it in items)
            SizedBox(
              width: w,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(it.$1, style: TextStyle(fontSize: 11, color: c.muted)),
                Text(it.$2, style: const TextStyle(fontWeight: FontWeight.w800)),
              ]),
            ),
        ]);
      }),
    ]);
  }
}

Future<void> showGwBreakdown(BuildContext context, Bootstrap b, PlayerGwStat s) {
  return showModalBottomSheet<void>(
    context: context, useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
        child: GwBreakdown(bootstrap: b, stat: s),
      ),
    ),
  );
}

// ============================================================ opponent sheet

/// Opponent preview for an upcoming fixture: league position and form
/// (calculated from official results) and its most dangerous FPL players.
Future<void> showOpponentSheet(
    BuildContext context, Bootstrap b, PlayerFixture f) {
  return showModalBottomSheet<void>(
    context: context, useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => _OpponentSheet(bootstrap: b, fixture: f),
  );
}

class _OpponentSheet extends ConsumerWidget {
  const _OpponentSheet({required this.bootstrap, required this.fixture});
  final Bootstrap bootstrap;
  final PlayerFixture fixture;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final b = bootstrap;
    final f = fixture;
    final opp = b.team(f.opponent);
    final fixtures = ref.watch(fixturesProvider).value?.data;
    final table = fixtures == null ? null : computeTeamTable(b, fixtures);
    final row = table?.where((r) => r.team.id == f.opponent).firstOrNull;
    final pos = row == null ? null : table!.indexOf(row) + 1;
    final threats = b.players.where((p) => p.teamId == f.opponent && !p.removed).toList()
      ..sort((x, y) => y.totalPoints.compareTo(x.totalPoints));

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            TeamBadge(opp?.shortName ?? '', size: 44),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(opp?.name ?? '—', style: Theme.of(context).textTheme.titleLarge),
                Text(
                  '${f.event == null ? 'Date TBC' : 'GW${f.event}'} · ${f.isHome ? 'Home' : 'Away'} · ${Fmt.kickoff(f.kickoff)}',
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
              ]),
            ),
            FdrChip(label: 'FDR ${f.difficulty}', difficulty: f.difficulty),
          ]),
          if (row != null) ...[
            const SizedBox(height: Gap.l),
            Row(children: [
              Expanded(child: StatTile(label: 'Position', value: '$pos', calculated: true)),
              Expanded(child: StatTile(label: 'Points', value: '${row.points}', calculated: true)),
              Expanded(child: StatTile(label: 'Scored', value: '${row.gf}', calculated: true)),
              Expanded(child: StatTile(label: 'Conceded', value: '${row.ga}', calculated: true)),
            ]),
            const SizedBox(height: Gap.m),
            Row(children: [
              Text('Form  ', style: TextStyle(color: c.muted, fontSize: 12)),
              for (final r in row.form.reversed.take(5).toList().reversed)
                Container(
                  margin: const EdgeInsets.only(right: 4),
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: r == 'W' ? c.success : r == 'L' ? c.danger : c.muted,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(r,
                      style: const TextStyle(
                          color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900)),
                ),
            ]),
          ],
          if (threats.isNotEmpty) ...[
            const SizedBox(height: Gap.l),
            Text('Their top FPL players',
                style: TextStyle(fontWeight: FontWeight.w700, color: c.muted, fontSize: 12)),
            const SizedBox(height: Gap.s),
            for (final p in threats.take(3))
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: PlayerPhoto(
                  playerCode: p.code,
                  tint: TeamStyle.of(opp?.shortName ?? '').primary,
                  size: 36,
                  fallback: Shirt(teamShort: opp?.shortName ?? '', goalkeeper: p.positionId == 1, size: 30),
                ),
                title: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${b.positionShort(p.positionId)} · ${Fmt.price(p.nowCost)}'),
                trailing: Text('${p.totalPoints} pts',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
                onTap: () {
                  Navigator.pop(context);
                  context.push('/player/${p.id}');
                },
              ),
          ],
          const DataSourceNote(
              text: 'Position, points and form are calculated from official FPL results.'),
        ]),
      ),
    );
  }
}

// ============================================================== stat ranking

/// A season stat that can be ranked among players in the same position.
class RankedStat {
  const RankedStat(this.label, this.value, {this.metric, this.decimals = 0, this.calculated = false});
  final String label;
  final String value;

  /// Higher is better. Null when ranking makes no sense (cards, conceded).
  final double Function(Player p)? metric;
  final int decimals;
  final bool calculated;
}

/// Grid of season stats. Tapping a rankable stat shows where the player
/// stands among everyone in the same position.
class RankedStatGrid extends StatelessWidget {
  const RankedStatGrid({super.key, required this.bootstrap, required this.player, required this.items});
  final Bootstrap bootstrap;
  final Player player;
  final List<RankedStat> items;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth > 420 ? 4 : 3;
      final w = (box.maxWidth - (cols - 1) * Gap.s) / cols;
      return Wrap(
        spacing: Gap.s,
        runSpacing: Gap.s,
        children: [
          for (final it in items)
            SizedBox(
              width: w,
              child: InkWell(
                key: Key('stat_${it.label}'),
                borderRadius: BorderRadius.circular(Gap.radiusS),
                onTap: it.metric == null ? null : () => _showRanking(context, it),
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Stack(children: [
                    StatTile(label: it.label, value: it.value, calculated: it.calculated),
                    if (it.metric != null)
                      Positioned(
                        right: 0,
                        bottom: 2,
                        child: Icon(Icons.leaderboard_rounded,
                            size: 13, color: c.muted.withValues(alpha: 0.6)),
                      ),
                  ]),
                ),
              ),
            ),
        ],
      );
    });
  }

  void _showRanking(BuildContext context, RankedStat stat) {
    final pos = bootstrap.positionById[player.positionId];
    final peers = bootstrap.players
        .where((p) => p.positionId == player.positionId && !p.removed)
        .toList()
      ..sort((a, b) => stat.metric!(b).compareTo(stat.metric!(a)));
    final myValue = stat.metric!(player);
    // Rank = 1 + number of peers strictly better (ties share a rank).
    final rank = 1 + peers.where((p) => stat.metric!(p) > myValue).length;
    final c = AppColors.of(context);
    String fmt(double v) => v.toStringAsFixed(stat.decimals);

    showModalBottomSheet<void>(
      context: context, useRootNavigator: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.75),
          child: ListView(
            key: const Key('ranking_sheet'),
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
            children: [
              Text(stat.label, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                '${player.webName} ranks #$rank of ${peers.length} ${pos?.plural.toLowerCase() ?? 'players'}',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: Gap.s),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: peers.isEmpty ? 0 : 1 - (rank - 1) / peers.length,
                ),
              ),
              const SizedBox(height: 4),
              Text('Better than ${peers.isEmpty ? 0 : ((peers.length - rank) / peers.length * 100).round()}% of them',
                  style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: Gap.m),
              Text('Top 10', style: TextStyle(fontWeight: FontWeight.w700, color: c.muted, fontSize: 12)),
              for (var i = 0; i < math.min(10, peers.length); i++)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  selected: peers[i].id == player.id,
                  leading: SizedBox(
                    width: 24,
                    child: Text('${1 + peers.where((p) => stat.metric!(p) > stat.metric!(peers[i])).length}',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                  title: Text(peers[i].webName, style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(bootstrap.teamShort(peers[i].teamId)),
                  trailing: Text(fmt(stat.metric!(peers[i])),
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  onTap: peers[i].id == player.id
                      ? null
                      : () {
                          Navigator.pop(ctx);
                          context.push('/player/${peers[i].id}');
                        },
                ),
              if (stat.calculated) const DataSourceNote(),
            ],
          ),
        ),
      ),
    );
  }
}
