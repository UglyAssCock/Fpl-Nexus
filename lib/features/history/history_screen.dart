import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/history.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

class HistoryScreen extends ConsumerWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (!session.hasManager) {
      return Scaffold(
        appBar: AppBar(title: const Text('My history')),
        body: EmptyView(
          icon: Icons.history_rounded,
          title: 'No team connected',
          message: 'Connect your Manager ID to see your season history.',
          action: 'Connect',
          onAction: () => context.push('/connect'),
        ),
      );
    }
    final boot = ref.watch(bootstrapProvider);
    final history = ref.watch(myHistoryProvider);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My history'),
          bottom: const TabBar(tabs: [
            Tab(text: 'This season'),
            Tab(text: 'Transfers'),
            Tab(text: 'Past seasons'),
          ]),
        ),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (b) => AsyncView(
            value: history,
            onRetry: () => ref.invalidate(myHistoryProvider),
            data: (h) => h == null
                ? const SizedBox.shrink()
                : TabBarView(children: [
                    _SeasonTab(bootstrap: b.data, history: h.data, fetchedAt: h.fetchedAt, offline: h.offline),
                    _TransfersTab(bootstrap: b.data, entryId: session.managerId!),
                    _PastTab(history: h.data),
                  ]),
          ),
        ),
      ),
    );
  }
}

class _SeasonTab extends ConsumerWidget {
  const _SeasonTab({
    required this.bootstrap,
    required this.history,
    required this.fetchedAt,
    required this.offline,
  });

  final Bootstrap bootstrap;
  final EntryHistory history;
  final DateTime fetchedAt;
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final h = history;
    final c = AppColors.of(context);
    final p = Theme.of(context).colorScheme.primary;
    if (h.current.isEmpty) {
      return const EmptyView(
          icon: Icons.hourglass_empty_rounded,
          title: 'No gameweeks yet',
          message: 'History appears after your first gameweek is scored.');
    }
    final best = h.best!, worst = h.worst!;
    final avgGlobal = h.current
            .map((g) => bootstrap.eventById(g.event)?.averageScore ?? 0)
            .fold<int>(0, (a, b) => a + b) /
        h.current.length;
    final ranks = h.current.where((g) => g.overallRank != null).toList();
    final bestRank = ranks.isEmpty
        ? null
        : ranks.reduce((a, b) => a.overallRank! < b.overallRank! ? a : b);

    return RefreshIndicator(
      onRefresh: () => Refresh.home(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
        children: [
          if (offline) OfflineBanner(fetchedAt: fetchedAt),
          Row(children: [
            Expanded(
              child: AppCard(
                child: StatTile(
                  label: 'Best gameweek',
                  value: '${best.points}',
                  caption: 'GW${best.event}',
                  valueColor: c.success,
                ),
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: AppCard(
                child: StatTile(
                  label: 'Worst gameweek',
                  value: '${worst.points}',
                  caption: 'GW${worst.event}',
                  valueColor: c.danger,
                ),
              ),
            ),
          ]),
          const SizedBox(height: Gap.m),
          AppCard(
            child: Column(children: [
              Row(children: [
                Expanded(child: StatTile(label: 'Your average', value: Fmt.dec(h.averagePoints), calculated: true)),
                Expanded(child: StatTile(label: 'Global average', value: Fmt.dec(avgGlobal), calculated: true)),
                Expanded(
                    child: StatTile(
                        label: 'Best rank',
                        value: Fmt.compact(bestRank?.overallRank),
                        caption: bestRank == null ? null : 'GW${bestRank.event}')),
              ]),
              const Divider(height: Gap.xl),
              Row(children: [
                Expanded(child: StatTile(label: 'Transfers', value: '${h.totalTransfers}')),
                Expanded(
                    child: StatTile(
                        label: 'Hits taken',
                        value: h.totalHits == 0 ? '0' : '-${h.totalHits}',
                        valueColor: h.totalHits > 0 ? c.danger : null)),
                Expanded(child: StatTile(label: 'Bench points', value: '${h.totalBenchPoints}')),
              ]),
            ]),
          ),
          const SectionHeader('Overall rank progression', subtitle: 'Higher on the chart is better'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
            child: TrendChart(
              invertY: true,
              compactY: true,
              series: [
                ChartSeries('Overall rank', [
                  for (final g in h.current)
                    if (g.overallRank != null) (g.event.toDouble(), g.overallRank!.toDouble())
                ], p, fill: true),
              ],
            ),
          ),
          const SectionHeader('Gameweek rank progression'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
            child: TrendChart(
              invertY: true,
              compactY: true,
              series: [
                ChartSeries('GW rank', [
                  for (final g in h.current)
                    if (g.rank != null) (g.event.toDouble(), g.rank!.toDouble())
                ], const Color(0xFFF59E0B)),
              ],
            ),
          ),
          const SectionHeader('Points per gameweek', subtitle: 'Dashed line = your season average'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
            child: BarSeriesChart(
              values: [for (final g in h.current) (g.event, g.points.toDouble())],
              highlight: best.event,
              average: h.averagePoints,
            ),
          ),
          const SectionHeader('Team value'),
          AppCard(
            padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
            child: TrendChart(
              series: [
                ChartSeries('Value (£0.1m)', [
                  for (final g in h.current) (g.event.toDouble(), (g.value + g.bank).toDouble())
                ], const Color(0xFF60A5FA), fill: true),
              ],
            ),
          ),
          if (h.chips.isNotEmpty) ...[
            const SectionHeader('Chips used'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final ch in h.chips)
                  ListTile(
                    leading: const Icon(Icons.bolt_rounded),
                    title: Text(Fmt.chipName(ch.name), style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text(Fmt.dateTime(ch.time)),
                    trailing: Builder(builder: (context) {
                      final gw = h.current.where((g) => g.event == ch.event).firstOrNull;
                      return Text('GW${ch.event}${gw == null ? '' : ' · ${gw.points} pts'}',
                          style: const TextStyle(fontWeight: FontWeight.w800));
                    }),
                  ),
              ]),
            ),
          ],
          const SectionHeader('Gameweek by gameweek'),
          AppCard(
            padding: EdgeInsets.zero,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columnSpacing: 16,
                headingRowHeight: 36,
                dataRowMinHeight: 36,
                dataRowMaxHeight: 40,
                headingTextStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted),
                columns: const [
                  DataColumn(label: Text('GW')),
                  DataColumn(label: Text('PTS'), numeric: true),
                  DataColumn(label: Text('GW RANK'), numeric: true),
                  DataColumn(label: Text('OR'), numeric: true),
                  DataColumn(label: Text('TR'), numeric: true),
                  DataColumn(label: Text('HIT'), numeric: true),
                  DataColumn(label: Text('BENCH'), numeric: true),
                  DataColumn(label: Text('VALUE'), numeric: true),
                ],
                rows: [
                  for (final g in h.current.reversed)
                    DataRow(cells: [
                      DataCell(Text('${g.event}')),
                      DataCell(Text('${g.points}', style: const TextStyle(fontWeight: FontWeight.w800))),
                      DataCell(Text(Fmt.compact(g.rank))),
                      DataCell(Text(Fmt.compact(g.overallRank))),
                      DataCell(Text('${g.transfers}')),
                      DataCell(Text(g.transfersCost == 0 ? '–' : '-${g.transfersCost}')),
                      DataCell(Text('${g.pointsOnBench}')),
                      DataCell(Text(Fmt.priceShort(g.value))),
                    ]),
                ],
              ),
            ),
          ),
          const DataSourceNote(),
        ],
      ),
    );
  }
}

class _TransfersTab extends ConsumerWidget {
  const _TransfersTab({required this.bootstrap, required this.entryId});
  final Bootstrap bootstrap;
  final int entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transfers = ref.watch(transferHistoryProvider(entryId));
    final c = AppColors.of(context);
    return AsyncView(
      value: transfers,
      onRetry: () => ref.invalidate(transferHistoryProvider(entryId)),
      data: (t) {
        if (t.data.isEmpty) {
          return const EmptyView(icon: Icons.swap_horiz_rounded, title: 'No transfers made yet');
        }
        final byGw = <int, List<TransferRecord>>{};
        for (final x in t.data) {
          byGw.putIfAbsent(x.event, () => []).add(x);
        }
        final gws = byGw.keys.toList()..sort((a, b) => b.compareTo(a));
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
          children: [
            for (final gw in gws) ...[
              SectionHeader('Gameweek $gw', subtitle: '${byGw[gw]!.length} transfer(s)'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final x in byGw[gw]!)
                    ListTile(
                      dense: true,
                      title: Row(children: [
                        Icon(Icons.arrow_upward_rounded, size: 16, color: c.success),
                        Flexible(
                          child: Text(' ${bootstrap.player(x.elementIn)?.webName ?? '#${x.elementIn}'}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        Text('  ${Fmt.price(x.elementInCost)}', style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                      subtitle: Row(children: [
                        Icon(Icons.arrow_downward_rounded, size: 16, color: c.danger),
                        Flexible(child: Text(' ${bootstrap.player(x.elementOut)?.webName ?? '#${x.elementOut}'}')),
                        Text('  ${Fmt.price(x.elementOutCost)}', style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                      trailing: Text(Fmt.dateTime(x.time), style: TextStyle(fontSize: 11, color: c.muted)),
                    ),
                ]),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _PastTab extends StatelessWidget {
  const _PastTab({required this.history});
  final EntryHistory history;

  @override
  Widget build(BuildContext context) {
    final past = history.past.reversed.toList();
    if (past.isEmpty) {
      return const EmptyView(icon: Icons.event_note_rounded, title: 'No previous seasons', message: 'This is your first season — good luck!');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        AppCard(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: TrendChart(
            invertY: true,
            compactY: true,
            xLabel: 'Season ',
            series: [
              ChartSeries('Final rank', [
                for (var i = 0; i < history.past.length; i++)
                  if (history.past[i].rank != null) ((i + 1).toDouble(), history.past[i].rank!.toDouble())
              ], Theme.of(context).colorScheme.primary, fill: true),
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            for (final s in past)
              ListTile(
                title: Text(s.season, style: const TextStyle(fontWeight: FontWeight.w800)),
                subtitle: Text('${Fmt.number(s.totalPoints)} points'),
                trailing: Text(Fmt.rank(s.rank), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              ),
          ]),
        ),
      ],
    );
  }
}
