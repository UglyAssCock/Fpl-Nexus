import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_manager.dart';
import '../../ads/ad_providers.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/element_summary.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/states.dart';

class PlayerDetailScreen extends ConsumerStatefulWidget {
  const PlayerDetailScreen({super.key, required this.playerId});
  final int playerId;

  @override
  ConsumerState<PlayerDetailScreen> createState() => _PlayerDetailScreenState();
}

class _PlayerDetailScreenState extends ConsumerState<PlayerDetailScreen> {
  late final AdManager _ads;

  @override
  void initState() {
    super.initState();
    _ads = ref.read(adManagerProvider);
  }

  @override
  void dispose() {
    // Natural break: leaving a profile. Frequency caps apply.
    WidgetsBinding.instance.addPostFrameCallback((_) => _ads.onPlayerProfileClosed());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Player'),
        actions: [
          IconButton(
            tooltip: 'Compare',
            onPressed: () => context.push('/compare?ids=${widget.playerId}'),
            icon: const Icon(Icons.compare_arrows_rounded),
          ),
        ],
      ),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) {
          final p = b.data.player(widget.playerId);
          if (p == null) {
            return const EmptyView(
                icon: Icons.person_off_rounded,
                title: 'Player not found',
                message: 'This player is no longer listed in the game.');
          }
          return _Body(bootstrap: b.data, player: p);
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.bootstrap, required this.player});
  final Bootstrap bootstrap;
  final Player player;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(elementSummaryProvider(player.id));
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    final team = bootstrap.team(player.teamId);
    final p = player;
    final gi = p.goals + p.assists;

    return RefreshIndicator(
      onRefresh: () async {
        await ref.read(elementSummaryProvider(p.id).future);
        ref.invalidate(elementSummaryProvider(p.id));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
        children: [
          AppCard(
            child: Row(children: [
              Shirt(teamShort: team?.shortName ?? '', goalkeeper: p.positionId == 1, size: 64),
              const SizedBox(width: Gap.l),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.webName, style: t.headlineSmall),
                  Text(p.fullName, style: t.bodyMedium?.copyWith(color: c.muted)),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    Pill(team?.name ?? '—'),
                    Pill(bootstrap.positionById[p.positionId]?.singular ?? '—',
                        color: c.muted.withValues(alpha: 0.14), textColor: c.muted),
                    Pill(Fmt.price(p.nowCost),
                        color: c.success.withValues(alpha: 0.14), textColor: c.success),
                  ]),
                ]),
              ),
            ]),
          ),
          if (p.news.isNotEmpty) ...[
            const SizedBox(height: Gap.m),
            AppCard(
              borderColor: ((p.chanceNextRound ?? 0) >= 50 ? c.warning : c.danger).withValues(alpha: 0.6),
              child: Row(children: [
                Icon(Icons.medical_services_outlined,
                    color: (p.chanceNextRound ?? 0) >= 50 ? c.warning : c.danger),
                const SizedBox(width: Gap.m),
                Expanded(child: Text(p.news, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          ],
          const SectionHeader('Season stats', subtitle: 'Official FPL data'),
          AppCard(
            child: _StatGrid(items: [
              ('Total points', '${p.totalPoints}'),
              ('Form', Fmt.dec(p.form)),
              ('Pts / game', Fmt.dec(p.pointsPerGame)),
              ('Selected by', Fmt.pct(p.selectedByPercent)),
              ('Minutes', Fmt.number(p.minutes)),
              ('Starts', '${p.starts}'),
              ('Goals', '${p.goals}'),
              ('Assists', '${p.assists}'),
              ('Clean sheets', '${p.cleanSheets}'),
              ('xG', Fmt.dec(p.expectedGoals, digits: 2)),
              ('xA', Fmt.dec(p.expectedAssists, digits: 2)),
              ('xGI', Fmt.dec(p.expectedGoalInvolvements, digits: 2)),
              ('Bonus', '${p.bonus}'),
              ('BPS', '${p.bps}'),
              ('ICT index', Fmt.dec(p.ictIndex)),
              if (p.positionId <= 2) ('Goals conceded', '${p.goalsConceded}'),
              if (p.positionId == 1) ('Saves', '${p.saves}'),
              ('Def. contrib.', '${p.defensiveContribution}'),
              ('Yellow / red', '${p.yellowCards} / ${p.redCards}'),
              ('Since start', '${p.costChangeStart >= 0 ? '+' : '-'}£${(p.costChangeStart.abs() / 10).toStringAsFixed(1)}m'),
            ]),
          ),
          const SectionHeader('Calculated metrics', subtitle: 'Derived by Nexus XI from official data'),
          AppCard(
            child: Column(children: [
              _StatGrid(calculated: true, items: [
                ('Pts per £1m', Fmt.dec(p.pointsPerMillion)),
                ('Pts per 90', Fmt.dec(p.pointsPer90, digits: 2)),
                ('xGI per 90', Fmt.dec(p.xgiPer90, digits: 2)),
                ('G+A vs xGI', Fmt.dec(gi - p.expectedGoalInvolvements, digits: 2)),
                ('Mins per start', p.starts == 0 ? '—' : (p.minutes / p.starts).toStringAsFixed(0)),
                ('Net transfers (GW)', Fmt.compact(p.transfersInEvent - p.transfersOutEvent)),
              ]),
              const DataSourceNote(),
            ]),
          ),
          summary.when(
            loading: () => const Padding(
              padding: EdgeInsets.only(top: Gap.l),
              child: Shimmering(child: SkeletonBox(height: 220, radius: Gap.radius)),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.only(top: Gap.l),
              child: AppCard(
                child: ErrorView(
                    error: e,
                    compact: true,
                    onRetry: () => ref.invalidate(elementSummaryProvider(p.id))),
              ),
            ),
            data: (s) => _SummarySections(bootstrap: bootstrap, summary: s.data),
          ),
        ],
      ),
    );
  }
}

class _StatGrid extends StatelessWidget {
  const _StatGrid({required this.items, this.calculated = false});
  final List<(String, String)> items;
  final bool calculated;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth > 420 ? 4 : 3;
      final w = (box.maxWidth - (cols - 1) * Gap.m) / cols;
      return Wrap(
        spacing: Gap.m,
        runSpacing: Gap.l,
        children: [
          for (final it in items)
            SizedBox(
              width: w,
              child: StatTile(label: it.$1, value: it.$2, calculated: calculated),
            ),
        ],
      );
    });
  }
}

class _SummarySections extends StatelessWidget {
  const _SummarySections({required this.bootstrap, required this.summary});
  final Bootstrap bootstrap;
  final ElementSummary summary;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final upcoming = summary.fixtures.take(6).toList();
    final recent = summary.history.reversed.take(6).toList();
    final chartData = summary.history.length > 12
        ? summary.history.sublist(summary.history.length - 12)
        : summary.history;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Upcoming fixtures'),
      if (upcoming.isEmpty)
        const AppCard(child: Text('No upcoming fixtures scheduled.'))
      else
        AppCard(
          padding: const EdgeInsets.all(Gap.m),
          child: Column(children: [
            for (final f in upcoming)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(
                      width: 44,
                      child: Text(f.event == null ? 'TBC' : 'GW${f.event}',
                          style: TextStyle(color: c.muted, fontWeight: FontWeight.w700, fontSize: 12))),
                  TeamBadge(bootstrap.teamShort(f.opponent), size: 26),
                  const SizedBox(width: Gap.s),
                  Expanded(
                    child: Text(
                        '${bootstrap.team(f.opponent)?.name ?? '—'} (${f.isHome ? 'H' : 'A'})',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  ),
                  Text(Fmt.kickoff(f.kickoff), style: TextStyle(fontSize: 11.5, color: c.muted)),
                  const SizedBox(width: Gap.s),
                  FdrChip(label: '${f.difficulty}', difficulty: f.difficulty, width: 28),
                ]),
              ),
          ]),
        ),
      if (chartData.isNotEmpty) ...[
        const SectionHeader('Points per gameweek'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: BarSeriesChart(
            values: [for (final h in chartData) (h.round, h.totalPoints.toDouble())],
          ),
        ),
      ],
      if (recent.isNotEmpty) ...[
        const SectionHeader('Recent performances'),
        AppCard(
          padding: EdgeInsets.zero,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 38,
              dataRowMinHeight: 38,
              dataRowMaxHeight: 42,
              columnSpacing: 18,
              headingTextStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: c.muted),
              columns: const [
                DataColumn(label: Text('GW')),
                DataColumn(label: Text('OPP')),
                DataColumn(label: Text('PTS'), numeric: true),
                DataColumn(label: Text('MIN'), numeric: true),
                DataColumn(label: Text('G'), numeric: true),
                DataColumn(label: Text('A'), numeric: true),
                DataColumn(label: Text('CS'), numeric: true),
                DataColumn(label: Text('BON'), numeric: true),
                DataColumn(label: Text('xG'), numeric: true),
                DataColumn(label: Text('xA'), numeric: true),
              ],
              rows: [
                for (final h in recent)
                  DataRow(cells: [
                    DataCell(Text('${h.round}')),
                    DataCell(Text(
                        '${bootstrap.teamShort(h.opponent)} (${h.wasHome ? 'H' : 'A'}) ${h.teamHScore ?? '-'}-${h.teamAScore ?? '-'}')),
                    DataCell(Text('${h.totalPoints}', style: const TextStyle(fontWeight: FontWeight.w800))),
                    DataCell(Text('${h.minutes}')),
                    DataCell(Text('${h.goals}')),
                    DataCell(Text('${h.assists}')),
                    DataCell(Text('${h.cleanSheets}')),
                    DataCell(Text('${h.bonus}')),
                    DataCell(Text(h.expectedGoals.toStringAsFixed(2))),
                    DataCell(Text(h.expectedAssists.toStringAsFixed(2))),
                  ]),
              ],
            ),
          ),
        ),
      ],
      if (summary.past.isNotEmpty) ...[
        const SectionHeader('Previous seasons'),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(children: [
            for (final s in summary.past.reversed.take(6))
              ListTile(
                dense: true,
                title: Text(s.season, style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${s.minutes} min · ${s.goals} G · ${s.assists} A · ${Fmt.price(s.endCost)}'),
                trailing: Text('${s.totalPoints} pts',
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
          ]),
        ),
      ],
    ]);
  }
}
