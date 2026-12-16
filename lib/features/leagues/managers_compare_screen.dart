import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/entry.dart';
import '../../data/models/history.dart';
import '../../data/models/picks.dart';
import '../../data/repositories/fpl_repository.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

/// Colours used to tell compared managers apart (charts, chips).
const managerPalette = [
  Color(0xFF1F3BF5),
  Color(0xFFE8452C),
  Color(0xFF12A15A),
  Color(0xFFB64CE0),
  Color(0xFFF29D0C),
  Color(0xFF0FA3B1),
];

/// Everything needed to compare one manager.
class _ManagerData {
  _ManagerData(this.entry, this.history, this.picks);
  final Entry entry;
  final EntryHistory history;
  final GwPicks? picks;
}

final _managerDataProvider = FutureProvider.autoDispose
    .family<_ManagerData, ({int id, int? gw})>((ref, a) async {
  final e = await ref.watch(entryProvider(a.id).future);
  final h = await ref.watch(historyProvider(a.id).future);
  Fetched<GwPicks>? p;
  if (a.gw != null) {
    try {
      p = await ref.watch(picksProvider((entry: a.id, gw: a.gw!)).future);
    } catch (_) {
      p = null; // Entry did not play that gameweek.
    }
  }
  return _ManagerData(e.data, h.data, p?.data);
});

/// Side-by-side comparison of 2–6 managers (league rivals or a cup opponent).
class ManagersCompareScreen extends ConsumerWidget {
  const ManagersCompareScreen({super.key, required this.ids, this.gw});
  final List<int> ids;
  final int? gw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(title: Text(ids.length == 2 ? 'Head to head' : 'Compare managers')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) {
          final g = gw ?? b.data.currentGw;
          final all = [for (final id in ids.take(managerPalette.length)) ref.watch(_managerDataProvider((id: id, gw: g)))];
          final err = all.where((x) => x.hasError).firstOrNull;
          if (err != null) {
            return ErrorView(error: err.error!, onRetry: () => ref.invalidate(_managerDataProvider));
          }
          if (all.any((x) => !x.hasValue)) return const ListSkeleton();
          return _Body(bootstrap: b.data, gw: g, data: [for (final x in all) x.value!]);
        },
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.bootstrap, required this.gw, required this.data});
  final Bootstrap bootstrap;
  final int? gw;
  final List<_ManagerData> data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final live = gw == null ? null : ref.watch(liveProvider(gw!)).value?.data;
    int pts(int el) => live?.elements[el]?.totalPoints ?? 0;

    GwHistory? at(_ManagerData d) => d.history.current.where((h) => h.event == gw).firstOrNull;
    int sum(_ManagerData d, int Function(GwHistory) f) => d.history.current.fold(0, (a, h) => a + f(h));
    GwHistory? best(_ManagerData d) => d.history.current.isEmpty
        ? null
        : d.history.current.reduce((a, b) => b.points > a.points ? b : a);

    // Each metric: label, values, and whether higher is better (null = no winner).
    final rows = <(String, List<String>, List<num?>, bool?)>[
      ('Total points', [for (final d in data) Fmt.number(d.entry.overallPoints)],
          [for (final d in data) d.entry.overallPoints], true),
      ('Overall rank', [for (final d in data) Fmt.rank(d.entry.overallRank)],
          [for (final d in data) d.entry.overallRank], false),
      if (gw != null) ...[
        ('GW$gw points', [for (final d in data) '${at(d)?.points ?? '—'}'],
            [for (final d in data) at(d)?.points], true),
        ('GW$gw rank', [for (final d in data) Fmt.rank(at(d)?.rank)], [for (final d in data) at(d)?.rank], false),
        ('GW$gw captain', [
          for (final d in data)
            d.picks?.captain == null ? '—' : bootstrap.player(d.picks!.captain!.element)?.webName ?? '—'
        ], [for (final _ in data) null], null),
        ('GW$gw chip', [for (final d in data) d.picks?.activeChip == null ? '—' : Fmt.chipName(d.picks!.activeChip)],
            [for (final _ in data) null], null),
      ],
      ('Team value', [for (final d in data) Fmt.price(d.entry.value)], [for (final d in data) d.entry.value], true),
      ('Bank', [for (final d in data) Fmt.price(d.entry.bank)], [for (final d in data) d.entry.bank], null),
      ('Transfers', [for (final d in data) '${sum(d, (h) => h.transfers)}'], [for (final _ in data) null], null),
      ('Hits taken', [for (final d in data) sum(d, (h) => h.transfersCost) == 0 ? '0' : '-${sum(d, (h) => h.transfersCost)}'],
          [for (final d in data) sum(d, (h) => h.transfersCost)], false),
      ('Bench points', [for (final d in data) '${sum(d, (h) => h.pointsOnBench)}'],
          [for (final d in data) sum(d, (h) => h.pointsOnBench)], false),
      ('Best gameweek', [for (final d in data) best(d) == null ? '—' : '${best(d)!.points} (GW${best(d)!.event})'],
          [for (final d in data) best(d)?.points], true),
      ('Chips used', [for (final d in data) '${d.history.chips.length}'], [for (final _ in data) null], null),
      ('Seasons played', [for (final d in data) '${d.entry.yearsActive}'], [for (final _ in data) null], null),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < data.length; i++)
            ActionChip(
              avatar: CircleAvatar(backgroundColor: managerPalette[i], radius: 7),
              label: Text(data[i].entry.teamName, overflow: TextOverflow.ellipsis),
              onPressed: () => context.push('/manager/${data[i].entry.id}'),
            ),
        ]),
        const SectionHeader('Season at a glance'),
        AppCard(
          key: const Key('managers_compare_table'),
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(children: [
            for (final r in rows)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 7),
                child: Row(children: [
                  SizedBox(
                    width: data.length > 3 ? 84 : 112,
                    child: Text(r.$1.toUpperCase(),
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: c.muted)),
                  ),
                  for (var i = 0; i < data.length; i++)
                    Expanded(
                      child: Text(
                        r.$2[i],
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: _isBest(r.$3, i, r.$4) ? FontWeight.w900 : FontWeight.w500,
                          color: _isBest(r.$3, i, r.$4) ? managerPalette[i] : null,
                        ),
                      ),
                    ),
                ]),
              ),
          ]),
        ),
        const SectionHeader('Total points race'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: TrendChart(series: [
            for (var i = 0; i < data.length; i++)
              ChartSeries(data[i].entry.teamName,
                  [for (final h in data[i].history.current) (h.event.toDouble(), h.totalPoints.toDouble())],
                  managerPalette[i]),
          ]),
        ),
        const SectionHeader('Overall rank'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: TrendChart(invertY: true, compactY: true, series: [
            for (var i = 0; i < data.length; i++)
              ChartSeries(data[i].entry.teamName, [
                for (final h in data[i].history.current)
                  if (h.overallRank != null) (h.event.toDouble(), h.overallRank!.toDouble())
              ], managerPalette[i]),
          ]),
        ),
        if (data.length == 2 && data.every((d) => d.picks != null)) ...[
          SectionHeader('GW$gw squads', subtitle: 'Shared players and differentials'),
          _Differentials(bootstrap: bootstrap, a: data[0], b: data[1], points: pts),
        ],
      ],
    );
  }

  static bool _isBest(List<num?> v, int i, bool? higher) {
    if (higher == null || v[i] == null) return false;
    final vals = v.whereType<num>().toList();
    if (vals.length < 2) return false;
    final target = higher ? vals.reduce((a, b) => a > b ? a : b) : vals.reduce((a, b) => a < b ? a : b);
    return v[i] == target && vals.where((x) => x == target).length < vals.length;
  }
}

class _Differentials extends StatelessWidget {
  const _Differentials({required this.bootstrap, required this.a, required this.b, required this.points});
  final Bootstrap bootstrap;
  final _ManagerData a;
  final _ManagerData b;
  final int Function(int) points;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final xa = {for (final p in a.picks!.picks.where((p) => p.position <= 11)) p.element: p};
    final xb = {for (final p in b.picks!.picks.where((p) => p.position <= 11)) p.element: p};
    final shared = xa.keys.where(xb.containsKey).toList();
    final onlyA = xa.keys.where((k) => !xb.containsKey(k)).toList();
    final onlyB = xb.keys.where((k) => !xa.containsKey(k)).toList();
    int total(Map<int, Pick> m, List<int> ids) =>
        ids.fold(0, (s, id) => s + points(id) * (m[id]!.multiplier == 0 ? 1 : m[id]!.multiplier));

    Widget col(String title, Map<int, Pick> m, List<int> ids, Color color) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: FontWeight.w900, color: color)),
            Text('${ids.length} players · ${total(m, ids)} pts',
                style: TextStyle(fontSize: 11.5, color: c.muted)),
            const SizedBox(height: 6),
            for (final id in ids)
              InkWell(
                onTap: () => context.push('/player/$id'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(children: [
                    Expanded(
                      child: Text(
                          '${bootstrap.player(id)?.webName ?? '#$id'}${m[id]!.isCaptain ? ' (C)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13)),
                    ),
                    Text('${points(id) * (m[id]!.multiplier == 0 ? 1 : m[id]!.multiplier)}',
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    const SizedBox(width: Gap.s),
                  ]),
                ),
              ),
          ]),
        );

    return AppCard(
      key: const Key('managers_differentials'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          col(a.entry.teamName, xa, onlyA, managerPalette[0]),
          const SizedBox(width: Gap.m),
          col(b.entry.teamName, xb, onlyB, managerPalette[1]),
        ]),
        const Divider(height: Gap.xl),
        Text('SHARED STARTERS (${shared.length})',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: c.muted)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final id in shared) Pill('${bootstrap.player(id)?.webName ?? '#$id'} · ${points(id)}', dense: true),
        ]),
      ]),
    );
  }
}
