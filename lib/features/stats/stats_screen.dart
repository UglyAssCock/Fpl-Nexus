import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_providers.dart';
import '../../ads/ad_widgets.dart';
import '../../ads/reward_gate.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/fixture_difficulty.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/states.dart';

class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final fixtures = ref.watch(fixturesProvider).value?.data ?? const <Fixture>[];
    return DefaultTabController(
      length: 5,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Statistics'),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Leaders'),
              Tab(text: 'Value & form'),
              Tab(text: 'Transfers'),
              Tab(text: 'Teams'),
              Tab(text: 'Insights'),
            ],
          ),
        ),
        bottomNavigationBar: const AdaptiveBanner(),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (b) => TabBarView(children: [
            _LeadersTab(b: b.data),
            _ValueTab(b: b.data),
            _TransfersTab(b: b.data),
            _TeamsTab(b: b.data, fixtures: fixtures),
            _InsightsTab(b: b.data),
          ]),
        ),
      ),
    );
  }
}

/// A ranked list card with a proportional bar per row.
class RankingCard extends StatelessWidget {
  const RankingCard({
    super.key,
    required this.title,
    required this.bootstrap,
    required this.players,
    required this.metric,
    required this.display,
    this.subtitle,
    this.limit = 10,
    this.calculated = false,
  });

  final String title;
  final String? subtitle;
  final Bootstrap bootstrap;
  final List<Player> players;
  final num Function(Player) metric;
  final String Function(Player) display;
  final int limit;
  final bool calculated;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final top = players.take(limit).toList();
    final maxV = top.isEmpty ? 1.0 : top.map((p) => metric(p).toDouble()).fold<double>(0.0001, (a, b) => a > b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.l, Gap.xs, Gap.s),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              if (subtitle != null) Text(subtitle!, style: TextStyle(fontSize: 12, color: c.muted)),
            ]),
          ),
          if (calculated) const CalcMark(),
        ]),
      ),
      AppCard(
        padding: const EdgeInsets.symmetric(vertical: Gap.xs),
        child: top.isEmpty
            ? const Padding(padding: EdgeInsets.all(Gap.l), child: Text('No data yet.'))
            : Column(children: [
                for (var i = 0; i < top.length; i++)
                  InkWell(
                    onTap: () => context.push('/player/${top[i].id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 7),
                      child: Row(children: [
                        SizedBox(
                          width: 22,
                          child: Text('${i + 1}',
                              style: TextStyle(fontWeight: FontWeight.w800, color: c.muted, fontSize: 12.5)),
                        ),
                        Shirt(
                            teamShort: bootstrap.teamShort(top[i].teamId),
                            goalkeeper: top[i].positionId == 1,
                            size: 28),
                        const SizedBox(width: Gap.s),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(top[i].webName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: (metric(top[i]).toDouble() / maxV).clamp(0.0, 1.0),
                                minHeight: 4,
                                backgroundColor: c.cardBorder,
                                color: scheme.primary,
                              ),
                            ),
                          ]),
                        ),
                        const SizedBox(width: Gap.m),
                        SizedBox(
                          width: 62,
                          child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                            Text(display(top[i]),
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14)),
                            Text('${bootstrap.teamShort(top[i].teamId)} · ${Fmt.price(top[i].nowCost)}',
                                style: TextStyle(fontSize: 10.5, color: c.muted)),
                          ]),
                        ),
                      ]),
                    ),
                  ),
              ]),
      ),
    ]);
  }
}

List<Player> _sorted(Iterable<Player> src, num Function(Player) f, {bool desc = true}) {
  final l = src.where((p) => !p.removed).toList()
    ..sort((a, b) => desc ? f(b).compareTo(f(a)) : f(a).compareTo(f(b)));
  return l;
}

class _LeadersTab extends StatefulWidget {
  const _LeadersTab({required this.b});
  final Bootstrap b;
  @override
  State<_LeadersTab> createState() => _LeadersTabState();
}

class _LeadersTabState extends State<_LeadersTab> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = widget.b;
    Iterable<Player> pos(int id) => b.players.where((p) => p.positionId == id);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
      children: [
        RankingCard(
            title: 'Top scorers (FPL points)',
            bootstrap: b,
            players: _sorted(b.players, (p) => p.totalPoints),
            metric: (p) => p.totalPoints,
            display: (p) => '${p.totalPoints}'),
        RankingCard(
            title: 'Best goalkeepers',
            bootstrap: b,
            players: _sorted(pos(1), (p) => p.totalPoints),
            metric: (p) => p.totalPoints,
            display: (p) => '${p.totalPoints}',
            limit: 5),
        RankingCard(
            title: 'Best defenders',
            bootstrap: b,
            players: _sorted(pos(2), (p) => p.totalPoints),
            metric: (p) => p.totalPoints,
            display: (p) => '${p.totalPoints}',
            limit: 8),
        RankingCard(
            title: 'Best midfielders',
            bootstrap: b,
            players: _sorted(pos(3), (p) => p.totalPoints),
            metric: (p) => p.totalPoints,
            display: (p) => '${p.totalPoints}',
            limit: 8),
        RankingCard(
            title: 'Best forwards',
            bootstrap: b,
            players: _sorted(pos(4), (p) => p.totalPoints),
            metric: (p) => p.totalPoints,
            display: (p) => '${p.totalPoints}',
            limit: 8),
        RankingCard(
            title: 'Goals',
            bootstrap: b,
            players: _sorted(b.players, (p) => p.goals),
            metric: (p) => p.goals,
            display: (p) => '${p.goals}'),
        RankingCard(
            title: 'Assists',
            bootstrap: b,
            players: _sorted(b.players, (p) => p.assists),
            metric: (p) => p.assists,
            display: (p) => '${p.assists}'),
        RankingCard(
            title: 'Bonus points',
            bootstrap: b,
            players: _sorted(b.players, (p) => p.bonus),
            metric: (p) => p.bonus,
            display: (p) => '${p.bonus}'),
        RankingCard(
            title: 'Dream Team appearances',
            bootstrap: b,
            players: _sorted(b.players, (p) => p.dreamteamCount),
            metric: (p) => p.dreamteamCount,
            display: (p) => '${p.dreamteamCount}'),
      ],
    );
  }
}

class _ValueTab extends StatefulWidget {
  const _ValueTab({required this.b});
  final Bootstrap b;
  @override
  State<_ValueTab> createState() => _ValueTabState();
}

class _ValueTabState extends State<_ValueTab> with AutomaticKeepAliveClientMixin {
  double _differentialMax = 10;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = widget.b;
    final played = b.players.where((p) => p.minutes >= 270);
    final diffs = _sorted(
        b.players.where((p) => p.selectedByPercent < _differentialMax && p.minutes >= 180), (p) => p.form);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
      children: [
        RankingCard(
          title: 'Best value',
          subtitle: 'Points per £1m · at least 270 minutes',
          bootstrap: b,
          players: _sorted(played, (p) => p.pointsPerMillion),
          metric: (p) => p.pointsPerMillion,
          display: (p) => Fmt.dec(p.pointsPerMillion),
          calculated: true,
        ),
        RankingCard(
          title: 'Form rankings',
          subtitle: 'Official FPL form (average points over the last 30 days)',
          bootstrap: b,
          players: _sorted(b.players, (p) => p.form),
          metric: (p) => p.form,
          display: (p) => Fmt.dec(p.form),
        ),
        RankingCard(
          title: 'Points per game',
          bootstrap: b,
          players: _sorted(played, (p) => p.pointsPerGame),
          metric: (p) => p.pointsPerGame,
          display: (p) => Fmt.dec(p.pointsPerGame),
        ),
        Padding(
          padding: const EdgeInsets.only(top: Gap.l),
          child: Row(children: [
            Expanded(
              child: Text('Differentials: owned by under ${_differentialMax.toStringAsFixed(0)}%',
                  style: Theme.of(context).textTheme.titleSmall),
            ),
          ]),
        ),
        Slider(
          min: 1,
          max: 20,
          divisions: 19,
          value: _differentialMax,
          label: '${_differentialMax.toStringAsFixed(0)}%',
          onChanged: (v) => setState(() => _differentialMax = v),
        ),
        RankingCard(
          title: 'Differential picks',
          subtitle: 'Low ownership, sorted by form',
          bootstrap: b,
          players: diffs,
          metric: (p) => p.form,
          display: (p) => '${Fmt.dec(p.form)} · ${Fmt.pct(p.selectedByPercent)}',
        ),
      ],
    );
  }
}

class _TransfersTab extends StatelessWidget {
  const _TransfersTab({required this.b});
  final Bootstrap b;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
      children: [
        RankingCard(
          title: 'Most transferred in',
          subtitle: 'This gameweek',
          bootstrap: b,
          players: _sorted(b.players, (p) => p.transfersInEvent),
          metric: (p) => p.transfersInEvent,
          display: (p) => Fmt.compact(p.transfersInEvent),
        ),
        RankingCard(
          title: 'Most transferred out',
          subtitle: 'This gameweek',
          bootstrap: b,
          players: _sorted(b.players, (p) => p.transfersOutEvent),
          metric: (p) => p.transfersOutEvent,
          display: (p) => Fmt.compact(p.transfersOutEvent),
        ),
        RankingCard(
          title: 'Most owned',
          bootstrap: b,
          players: _sorted(b.players, (p) => p.selectedByPercent),
          metric: (p) => p.selectedByPercent,
          display: (p) => Fmt.pct(p.selectedByPercent),
        ),
        RankingCard(
          title: 'Biggest price risers',
          subtitle: 'Since the start of the season',
          bootstrap: b,
          players: _sorted(b.players, (p) => p.costChangeStart),
          metric: (p) => p.costChangeStart,
          display: (p) => '+£${(p.costChangeStart / 10).toStringAsFixed(1)}m',
        ),
      ],
    );
  }
}

class _TeamsTab extends StatelessWidget {
  const _TeamsTab({required this.b, required this.fixtures});
  final Bootstrap b;
  final List<Fixture> fixtures;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final table = computeTeamTable(b, fixtures);
    final fplPoints = <int, int>{};
    for (final p in b.players) {
      fplPoints[p.teamId] = (fplPoints[p.teamId] ?? 0) + p.totalPoints;
    }
    final byFpl = [...b.teams]..sort((x, y) => (fplPoints[y.id] ?? 0).compareTo(fplPoints[x.id] ?? 0));
    final maxFpl = fplPoints.values.fold<int>(1, (a, v) => v > a ? v : a);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        const SectionHeader('League table', subtitle: 'Calculated from official FPL results'),
        AppCard(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 14,
              headingRowHeight: 36,
              dataRowMinHeight: 36,
              dataRowMaxHeight: 40,
              headingTextStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted),
              columns: const [
                DataColumn(label: Text('#')),
                DataColumn(label: Text('CLUB')),
                DataColumn(label: Text('P'), numeric: true),
                DataColumn(label: Text('W'), numeric: true),
                DataColumn(label: Text('D'), numeric: true),
                DataColumn(label: Text('L'), numeric: true),
                DataColumn(label: Text('GF'), numeric: true),
                DataColumn(label: Text('GA'), numeric: true),
                DataColumn(label: Text('GD'), numeric: true),
                DataColumn(label: Text('CS'), numeric: true),
                DataColumn(label: Text('PTS'), numeric: true),
              ],
              rows: [
                for (var i = 0; i < table.length; i++)
                  DataRow(cells: [
                    DataCell(Text('${i + 1}')),
                    DataCell(Row(children: [
                      TeamBadge(table[i].team.shortName, size: 22),
                      const SizedBox(width: 6),
                      Text(table[i].team.shortName, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ])),
                    DataCell(Text('${table[i].played}')),
                    DataCell(Text('${table[i].won}')),
                    DataCell(Text('${table[i].drawn}')),
                    DataCell(Text('${table[i].lost}')),
                    DataCell(Text('${table[i].gf}')),
                    DataCell(Text('${table[i].ga}')),
                    DataCell(Text(Fmt.signed(table[i].gd))),
                    DataCell(Text('${table[i].cleanSheets}')),
                    DataCell(Text('${table[i].points}', style: const TextStyle(fontWeight: FontWeight.w900))),
                  ]),
              ],
            ),
          ),
        ),
        const DataSourceNote(),
        const SectionHeader('Total FPL points by club', subtitle: 'Sum of all players’ points (calc)'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(children: [
            for (final t in byFpl)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 5),
                child: Row(children: [
                  TeamBadge(t.shortName, size: 24),
                  const SizedBox(width: Gap.s),
                  SizedBox(width: 40, child: Text(t.shortName, style: const TextStyle(fontWeight: FontWeight.w700))),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (fplPoints[t.id] ?? 0) / maxFpl,
                        minHeight: 8,
                        backgroundColor: c.cardBorder,
                      ),
                    ),
                  ),
                  SizedBox(
                    width: 52,
                    child: Text('${fplPoints[t.id] ?? 0}',
                        textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ]),
              ),
          ]),
        ),
      ],
    );
  }
}

class _InsightsTab extends ConsumerWidget {
  const _InsightsTab({required this.b});
  final Bootstrap b;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unlocked = ref.watch(rewardProvider).isUnlocked(RewardFeature.advancedInsights);
    final remaining = ref.watch(rewardProvider).remaining(RewardFeature.advancedInsights);
    if (!unlocked) {
      return EmptyView(
        icon: Icons.workspace_premium_rounded,
        title: 'Advanced insights report',
        message:
            'Expected-stats deep dive: over/under-performers vs xG, xGI per 90 leaders and value efficiency. '
            'Unlock free for 24 hours by watching one optional ad. Everything else in the app stays free.',
        action: 'Unlock report',
        onAction: () => offerReward(context, ref, RewardFeature.advancedInsights),
      );
    }
    final regulars = b.players.where((p) => p.minutes >= 450);
    final over = _sorted(regulars.where((p) => p.positionId > 1), (p) => p.goals - p.expectedGoals);
    final under = _sorted(regulars.where((p) => p.positionId > 1), (p) => p.goals - p.expectedGoals, desc: false);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        Pill('Unlocked · ${remaining.inHours}h ${remaining.inMinutes.remainder(60)}m left',
            icon: Icons.lock_open_rounded),
        RankingCard(
          title: 'xGI per 90 leaders',
          subtitle: 'At least 450 minutes',
          bootstrap: b,
          players: _sorted(regulars, (p) => p.xgiPer90),
          metric: (p) => p.xgiPer90,
          display: (p) => Fmt.dec(p.xgiPer90, digits: 2),
          calculated: true,
        ),
        RankingCard(
          title: 'Over-performing xG',
          subtitle: 'Goals minus expected goals — may regress',
          bootstrap: b,
          players: over,
          metric: (p) => p.goals - p.expectedGoals,
          display: (p) => '+${Fmt.dec(p.goals - p.expectedGoals)}',
          calculated: true,
        ),
        RankingCard(
          title: 'Under-performing xG',
          subtitle: 'Fewer goals than expected — potential upside',
          bootstrap: b,
          players: under,
          metric: (p) => -(p.goals - p.expectedGoals),
          display: (p) => Fmt.dec(p.goals - p.expectedGoals),
          calculated: true,
        ),
        RankingCard(
          title: 'Points per 90',
          subtitle: 'At least 450 minutes',
          bootstrap: b,
          players: _sorted(regulars, (p) => p.pointsPer90),
          metric: (p) => p.pointsPer90,
          display: (p) => Fmt.dec(p.pointsPer90, digits: 2),
          calculated: true,
        ),
        RankingCard(
          title: 'xGI per £1m',
          subtitle: 'Expected involvement value',
          bootstrap: b,
          players: _sorted(regulars, (p) => p.expectedGoalInvolvements / (p.nowCost / 10)),
          metric: (p) => p.expectedGoalInvolvements / (p.nowCost / 10),
          display: (p) => Fmt.dec(p.expectedGoalInvolvements / (p.nowCost / 10), digits: 2),
          calculated: true,
        ),
        const DataSourceNote(),
      ],
    );
  }
}
