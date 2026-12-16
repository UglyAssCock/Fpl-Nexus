import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../domain/insights.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';
import 'player_scope.dart';

/// Price changes: FPL's own outlook for tonight, recent changes and the
/// purchase / selling prices of the user's squad.
class PriceChangesScreen extends ConsumerStatefulWidget {
  const PriceChangesScreen({super.key});

  @override
  ConsumerState<PriceChangesScreen> createState() => _PriceChangesScreenState();
}

class _PriceChangesScreenState extends ConsumerState<PriceChangesScreen> {
  PlayerScope _scope = const PlayerScope();

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootstrapProvider);
    final squad = ref.watch(mySquadProvider).value;
    final myIds = <int>{for (final p in squad?.picks ?? const []) p.element};
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Price changes'),
          bottom: const TabBar(tabs: [
            Tab(key: Key('price_tab_predictions'), text: 'Predictions'),
            Tab(key: Key('price_tab_recent'), text: 'Recent'),
            Tab(key: Key('price_tab_mine'), text: 'My squad'),
          ]),
        ),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (bf) {
            final b = bf.data;
            final filter = PlayerScopeBar(
              bootstrap: b,
              scope: _scope,
              hasMyTeam: myIds.isNotEmpty,
              onChanged: (s) => setState(() => _scope = s),
            );
            final pool = b.players.where((p) => !p.removed && _scope.matches(p, myIds)).toList();
            return TabBarView(children: [
              _Predictions(bootstrap: b, players: pool, filter: filter),
              _Recent(bootstrap: b, players: pool, filter: filter),
              _MySquad(bootstrap: b),
            ]);
          },
        ),
      ),
    );
  }
}

Color outlookColor(BuildContext context, PriceOutlook o) {
  final c = AppColors.of(context);
  return switch (o) {
    PriceOutlook.veryLikelyRise => c.success,
    PriceOutlook.likelyRise => c.success.withValues(alpha: 0.7),
    PriceOutlook.unlikely => c.muted,
    PriceOutlook.likelyDrop => c.danger.withValues(alpha: 0.7),
    PriceOutlook.veryLikelyDrop => c.danger,
  };
}

class _Predictions extends StatefulWidget {
  const _Predictions({required this.bootstrap, required this.players, required this.filter});
  final Bootstrap bootstrap;
  final List<Player> players;
  final Widget filter;

  @override
  State<_Predictions> createState() => _PredictionsState();
}

class _PredictionsState extends State<_Predictions> with AutomaticKeepAliveClientMixin {
  PriceOutlook? _level;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = AppColors.of(context);
    final b = widget.bootstrap;
    final by = <PriceOutlook, List<Player>>{for (final o in PriceOutlook.values) o: []};
    for (final p in widget.players) {
      by[priceOutlook(p)]!.add(p);
    }
    for (final l in by.values) {
      l.sort((a, z) => z.priceChangePercent.abs().compareTo(a.priceChangePercent.abs()));
    }
    final shown = _level == null
        ? [
            ...by[PriceOutlook.veryLikelyRise]!,
            ...by[PriceOutlook.likelyRise]!,
            ...by[PriceOutlook.veryLikelyDrop]!,
            ...by[PriceOutlook.likelyDrop]!,
          ]
        : by[_level]!;
    return ListView(
      key: const Key('price_predictions'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        widget.filter,
        const SizedBox(height: Gap.s),
        Wrap(spacing: 6, runSpacing: 6, children: [
          ChoiceChip(
            label: const Text('All movers'),
            selected: _level == null,
            onSelected: (_) => setState(() => _level = null),
          ),
          for (final o in PriceOutlook.values.reversed)
            ChoiceChip(
              key: Key('outlook_${o.name}'),
              avatar: CircleAvatar(radius: 5, backgroundColor: outlookColor(context, o)),
              label: Text('${o.label} (${by[o]!.length})'),
              selected: _level == o,
              onSelected: (_) => setState(() => _level = o),
            ),
        ]),
        const SizedBox(height: Gap.m),
        if (shown.isEmpty)
          AppCard(child: Text('No players at this level right now.', style: TextStyle(color: c.muted)))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final p in shown.take(150)) _PredictionRow(bootstrap: b, player: p),
            ]),
          ),
        const SizedBox(height: Gap.s),
        Text(
          'Levels come from FPL\'s official price-change projections. Prices change overnight; '
          'FPL can also lock a price (for example around deadlines).',
          style: TextStyle(fontSize: 11.5, color: c.muted),
        ),
      ],
    );
  }
}

class _PredictionRow extends StatelessWidget {
  const _PredictionRow({required this.bootstrap, required this.player});
  final Bootstrap bootstrap;
  final Player player;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = player;
    final o = priceOutlook(p);
    final net = p.transfersInEvent - p.transfersOutEvent;
    final progress = (p.priceChangePercent / 100).clamp(-1.0, 1.0);
    final locked = p.priceLockedUntil != null && p.priceLockedUntil!.isAfter(DateTime.now());
    return InkWell(
      key: Key('pred_${p.id}'),
      onTap: () => context.push('/player/${p.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 10),
        child: Column(children: [
          Row(children: [
            TeamBadge(bootstrap.teamShort(p.teamId), size: 26),
            const SizedBox(width: Gap.s),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w800)),
                Text(
                  '${bootstrap.positionShort(p.positionId)} · ${Fmt.price(p.nowCost)} · '
                  '${p.selectedByPercent.toStringAsFixed(1)}% owned · net ${net >= 0 ? '+' : ''}${Fmt.compact(net)} this GW',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.muted),
                ),
              ]),
            ),
            const SizedBox(width: Gap.s),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(o.label,
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: outlookColor(context, o))),
              Text(locked ? 'Locked' : '${p.priceChangePercent.toStringAsFixed(0)}%',
                  style: TextStyle(fontSize: 11, color: c.muted)),
            ]),
          ]),
          const SizedBox(height: 6),
          // Progress to the next change: left = fall, right = rise.
          SizedBox(
            height: 5,
            child: Row(children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FractionallySizedBox(
                    widthFactor: progress < 0 ? -progress : 0,
                    child: Container(color: c.danger),
                  ),
                ),
              ),
              Container(width: 1.5, color: c.ink),
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: progress > 0 ? progress : 0,
                    child: Container(color: c.success),
                  ),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Recent extends StatelessWidget {
  const _Recent({required this.bootstrap, required this.players, required this.filter});
  final Bootstrap bootstrap;
  final List<Player> players;
  final Widget filter;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final b = bootstrap;
    final changed = players.where((p) => p.costChangeEvent != 0).toList()
      ..sort((a, z) => z.costChangeEvent.compareTo(a.costChangeEvent));
    final season = players.where((p) => p.costChangeStart != 0).toList()
      ..sort((a, z) => z.costChangeStart.compareTo(a.costChangeStart));
    Widget row(Player p, int change) => ListTile(
          key: Key('recent_${p.id}'),
          dense: true,
          onTap: () => context.push('/player/${p.id}'),
          leading: TeamBadge(b.teamShort(p.teamId), size: 24),
          title: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('${b.positionShort(p.positionId)} · ${Fmt.price(p.nowCost - change)} → ${Fmt.price(p.nowCost)}'),
          trailing: Text('${change > 0 ? '+' : '−'}£${(change.abs() / 10).toStringAsFixed(1)}m',
              style: TextStyle(fontWeight: FontWeight.w900, color: change > 0 ? c.success : c.danger)),
        );
    return ListView(
      key: const Key('price_recent'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        filter,
        SectionHeader('This gameweek (${changed.length})', subtitle: 'Change · previous → new price'),
        if (changed.isEmpty)
          AppCard(child: Text('No price changes so far this gameweek.', style: TextStyle(color: c.muted)))
        else
          AppCard(padding: EdgeInsets.zero, child: Column(children: [for (final p in changed) row(p, p.costChangeEvent)])),
        SectionHeader('Season so far (${season.length})', subtitle: 'Since the opening price'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [for (final p in season.take(60)) row(p, p.costChangeStart)]),
        ),
      ],
    );
  }
}

class _MySquad extends ConsumerWidget {
  const _MySquad({required this.bootstrap});
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final b = bootstrap;
    final session = ref.watch(sessionProvider);
    if (!session.hasManager) {
      return EmptyView(
        icon: Icons.person_search_rounded,
        title: 'Connect your team',
        message: 'Link your Manager ID to see price outlooks for your squad.',
        action: 'Connect',
        onAction: () => context.push('/connect'),
      );
    }
    return AsyncView(
      value: ref.watch(mySquadProvider),
      onRetry: () => ref.invalidate(mySquadProvider),
      data: (s) {
        if (s == null) return const SizedBox.shrink();
        final official = s.myTeam != null;
        final picks = s.picks.toList()..sort((a, z) => a.position.compareTo(z.position));
        final squadValue = picks.fold<int>(
            0, (a, pk) => a + (pk.sellingPrice ?? b.player(pk.element)?.nowCost ?? 0));
        return ListView(
          key: const Key('price_mine'),
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
          children: [
            if (!official)
              AppCard(
                color: c.highlight,
                child: Text(
                  'Purchase and selling prices are private: sign in to see them. Showing current prices and outlooks only.',
                  style: TextStyle(color: c.onHighlight, fontWeight: FontWeight.w700),
                ),
              ),
            const SizedBox(height: Gap.s),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final pick in picks)
                  if (b.player(pick.element) case final p?)
                    Builder(builder: (context) {
                      final o = priceOutlook(p);
                      final sell = pick.sellingPrice;
                      return ListTile(
                        key: Key('mine_${p.id}'),
                        dense: true,
                        onTap: () => context.push('/player/${p.id}'),
                        leading: TeamBadge(b.teamShort(p.teamId), size: 24),
                        title: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w800)),
                        subtitle: Text(
                          official && pick.purchasePrice != null
                              ? 'Bought ${Fmt.price(pick.purchasePrice!)} · sells ${Fmt.price(sell ?? p.nowCost)} · now ${Fmt.price(p.nowCost)}'
                              : 'Now ${Fmt.price(p.nowCost)}',
                        ),
                        trailing: Text(o.label,
                            textAlign: TextAlign.right,
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: outlookColor(context, o))),
                      );
                    }),
              ]),
            ),
            if (official)
              Padding(
                padding: const EdgeInsets.only(top: Gap.m),
                child: Text(
                  'Selling value of your squad: ${Fmt.price(squadValue)}. FPL keeps half of any rise (rounded down) when you sell.',
                  style: TextStyle(fontSize: 12, color: c.muted),
                ),
              ),
          ],
        );
      },
    );
  }
}
