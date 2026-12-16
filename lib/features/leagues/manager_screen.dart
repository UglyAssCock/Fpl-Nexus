import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/entry.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
import '../../ui/widgets/states.dart';

/// Public profile of any manager (league members etc.).
class ManagerScreen extends ConsumerWidget {
  const ManagerScreen({super.key, required this.entryId});
  final int entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entry = ref.watch(entryProvider(entryId));
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Manager')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) => AsyncView(
          value: entry,
          onRetry: () => ref.invalidate(entryProvider(entryId)),
          data: (e) => _Body(bootstrap: b.data, entry: e.data),
        ),
      ),
    );
  }
}

class _Body extends ConsumerWidget {
  const _Body({required this.bootstrap, required this.entry});
  final Bootstrap bootstrap;
  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    final history = ref.watch(historyProvider(entry.id));
    final gw = bootstrap.currentGw;
    final picks = gw == null ? null : ref.watch(picksProvider((entry: entry.id, gw: gw)));

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
      children: [
        AppCard(
          child: Row(children: [
            InitialsAvatar(entry.initials, seed: '${entry.id}', size: 56),
            const SizedBox(width: Gap.l),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.teamName, style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(entry.managerName, style: t.bodyMedium?.copyWith(color: c.muted)),
                const SizedBox(height: 4),
                Wrap(spacing: 6, children: [
                  if (entry.regionName.isNotEmpty) Pill(entry.regionName, dense: true),
                  if (entry.favouriteTeam != null)
                    Pill('Supports ${bootstrap.teamShort(entry.favouriteTeam!)}', dense: true),
                  if (entry.yearsActive > 0) Pill('${entry.yearsActive} seasons', dense: true),
                ]),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: Gap.m),
        AppCard(
          child: Column(children: [
            Row(children: [
              Expanded(child: StatTile(label: 'Overall rank', value: Fmt.rank(entry.overallRank))),
              Expanded(child: StatTile(label: 'Total points', value: Fmt.number(entry.overallPoints))),
            ]),
            const Divider(height: Gap.xl),
            IntrinsicHeight(
              key: const Key('manager_gw_stats'),
              child: Row(children: [
                Expanded(child: StatTile(label: 'GW points', value: '${entry.eventPoints}')),
                const VerticalDivider(width: Gap.l),
                Expanded(child: StatTile(label: 'GW rank', value: Fmt.rank(entry.eventRank))),
              ]),
            ),
            const Divider(height: Gap.xl),
            IntrinsicHeight(
              child: Row(children: [
                Expanded(child: StatTile(label: 'Value', value: Fmt.price(entry.value))),
                const VerticalDivider(width: Gap.l),
                Expanded(child: StatTile(label: 'Bank', value: Fmt.price(entry.bank))),
              ]),
            ),
          ]),
        ),
        history.when(
          loading: () => const Padding(
              padding: EdgeInsets.only(top: Gap.l),
              child: Shimmering(child: SkeletonBox(height: 200, radius: Gap.radius))),
          error: (e, _) => Padding(
            padding: const EdgeInsets.only(top: Gap.l),
            child: AppCard(child: ErrorView(error: e, compact: true)),
          ),
          data: (h) => h.data.current.isEmpty
              ? const SizedBox.shrink()
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SectionHeader('Overall rank'),
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
                    child: TrendChart(
                      invertY: true,
                      compactY: true,
                      series: [
                        ChartSeries(
                          'Rank',
                          [
                            for (final x in h.data.current)
                              if (x.overallRank != null) (x.event.toDouble(), x.overallRank!.toDouble())
                          ],
                          Theme.of(context).colorScheme.primary,
                          fill: true,
                        ),
                      ],
                    ),
                  ),
                  if (h.data.chips.isNotEmpty) ...[
                    const SectionHeader('Chips played'),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final ch in h.data.chips) Pill('${Fmt.chipName(ch.name)} · GW${ch.event}'),
                    ]),
                  ],
                ]),
        ),
        if (picks != null)
          picks.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (p) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionHeader('Team · ${bootstrap.eventById(gw!)?.name ?? 'GW$gw'}',
                  subtitle: p.data.activeChip == null ? null : '${Fmt.chipName(p.data.activeChip)} played'),
              PitchView(
                bootstrap: bootstrap,
                picks: p.data.picks,
                label: (pick, player) => (
                  top: '',
                  bottom: '${(player?.eventPoints ?? 0) * (pick.multiplier == 0 ? 1 : pick.multiplier)} pts',
                  bottomColor: null,
                ),
                onTap: (pick) => context.push('/player/${pick.element}'),
              ),
            ]),
          ),
        if (entry.classicLeagues.where((l) => l.isPrivate).isNotEmpty) ...[
          const SectionHeader('Invitational leagues'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final l in entry.classicLeagues.where((l) => l.isPrivate).take(10))
                ListTile(
                  dense: true,
                  title: Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(Fmt.rank(l.entryRank), style: const TextStyle(fontWeight: FontWeight.w800)),
                  onTap: () => context.push('/league/${l.id}'),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}
