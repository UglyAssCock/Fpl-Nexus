import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../account/accounts_screen.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/entry.dart';
import '../../data/models/history.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/brand.dart';
import '../../ui/widgets/charts.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/countdown.dart';
import '../../ui/widgets/states.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: AsyncView(
          value: boot,
          loading: const DashboardSkeleton(),
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (b) => RefreshIndicator(
            onRefresh: () => Refresh.home(ref),
            child: _HomeBody(bootstrap: b.data, fetchedAt: b.fetchedAt, offline: b.offline),
          ),
        ),
      ),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({required this.bootstrap, required this.fetchedAt, required this.offline});
  final Bootstrap bootstrap;
  final DateTime fetchedAt;
  final bool offline;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final entry = ref.watch(myEntryProvider);
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        _Header(entry: entry.value?.data),
        const SizedBox(height: Gap.m),
        if (offline) OfflineBanner(fetchedAt: fetchedAt),
        _DeadlineCard(bootstrap: bootstrap),
        const SizedBox(height: Gap.m),
        if (!session.hasManager) ...[
          const _ConnectCard(),
          const SizedBox(height: Gap.m),
        ] else
          entry.when(
            data: (e) => e == null
                ? const SizedBox.shrink()
                : _ManagerSection(entry: e.data, bootstrap: bootstrap),
            loading: () => const Shimmering(child: SkeletonBox(height: 220, radius: Gap.radius)),
            error: (err, _) => AppCard(
              child: ErrorView(
                error: err,
                compact: true,
                onRetry: () => ref.invalidate(myEntryProvider),
              ),
            ),
          ),
        const SectionHeader('Quick access'),
        const _QuickGrid(),
        _GameweekSummary(bootstrap: bootstrap),
        const SizedBox(height: Gap.l),
        Center(child: FreshnessBadge(fetchedAt: fetchedAt, offline: offline)),
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({this.entry});
  final Entry? entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    final e = entry;
    final accounts = ref.watch(sessionProvider.select((s) => s.accounts.length));
    return Row(children: [
      Expanded(
        child: InkWell(
          key: const Key('home_account_switcher'),
          borderRadius: BorderRadius.circular(Gap.radius),
          onTap: accounts == 0 ? () => context.push('/connect') : () => showAccountSwitcher(context),
          child: Row(children: [
      if (e != null)
        InitialsAvatar(e.initials, seed: '${e.id}', size: 48)
      else
        const BrandMark(size: 44),
      const SizedBox(width: Gap.m),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(e?.managerName.isNotEmpty == true ? e!.managerName : 'Welcome',
              style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text(e?.teamName ?? 'Nexus XI · fantasy companion',
              style: t.bodyMedium?.copyWith(color: c.muted),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ]),
      ),
      if (accounts > 1) Icon(Icons.unfold_more_rounded, color: c.muted),
          ]),
        ),
      ),
      const SizedBox(width: Gap.s),
      IconButton.filledTonal(
        tooltip: 'Settings',
        onPressed: () => context.push('/settings'),
        icon: const Icon(Icons.settings_rounded),
      ),
    ]);
  }
}

class _DeadlineCard extends StatelessWidget {
  const _DeadlineCard({required this.bootstrap});
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final next = bootstrap.nextEvent;
    final current = bootstrap.currentEvent;
    final onP = scheme.onPrimary;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gap.radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [scheme.primary, Color.lerp(scheme.primary, Colors.black, 0.35)!],
        ),
      ),
      padding: const EdgeInsets.all(Gap.l),
      child: next == null || next.deadline == null
          ? Row(children: [
              Icon(Icons.flag_rounded, color: onP),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Text(
                  current == null ? 'Season starting soon' : 'Season complete — see you next year!',
                  style: TextStyle(color: onP, fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ])
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.timer_outlined, color: onP.withValues(alpha: 0.85), size: 18),
                const SizedBox(width: 6),
                Expanded(
                  child: Text('${next.name} deadline',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: onP.withValues(alpha: 0.9),
                          fontWeight: FontWeight.w700,
                          fontSize: 13)),
                ),
                if (bootstrap.isGameweekLive)
                  Pill('${current!.name} LIVE',
                      color: onP.withValues(alpha: 0.18), textColor: onP, dense: true),
              ]),
              const SizedBox(height: Gap.s),
              Countdown(
                target: next.deadline!,
                builder: (context, r, text) => FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                  text,
                  key: const Key('deadline_countdown'),
                  style: TextStyle(
                    color: onP,
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                ),
              ),
              Text(Fmt.kickoff(next.deadline),
                  style: TextStyle(color: onP.withValues(alpha: 0.85), fontSize: 13)),
            ]),
    );
  }
}

class _ConnectCard extends StatelessWidget {
  const _ConnectCard();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.link_rounded, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: Gap.s),
          Expanded(child: Text('Connect your FPL team', style: t.titleMedium)),
        ]),
        const SizedBox(height: Gap.s),
        Text(
          'Link your Manager ID to see your rank, points, squad, leagues and history here.',
          style: t.bodyMedium?.copyWith(color: c.muted),
        ),
        const SizedBox(height: Gap.m),
        FilledButton(
          key: const Key('home_connect'),
          onPressed: () => context.push('/connect'),
          child: const Text('Connect'),
        ),
      ]),
    );
  }
}

class _ManagerSection extends ConsumerWidget {
  const _ManagerSection({required this.entry, required this.bootstrap});
  final Entry entry;
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final history = ref.watch(myHistoryProvider).value?.data;
    final squad = ref.watch(mySquadProvider).value;
    final myTeam = ref.watch(myTeamProvider).value?.data;
    final session = ref.watch(sessionProvider);
    final last = history?.current.lastOrNull;
    final prev = history != null && history.current.length > 1
        ? history.current[history.current.length - 2]
        : null;
    final rankDelta = (last?.overallRank != null && prev?.overallRank != null)
        ? prev!.overallRank! - last!.overallRank!
        : 0;

    String playerName(int? id) => id == null ? '—' : (bootstrap.player(id)?.webName ?? '—');
    final captain = squad?.picks.where((p) => p.isCaptain).firstOrNull;
    final vice = squad?.picks.where((p) => p.isViceCaptain).firstOrNull;
    final avg = bootstrap.currentEvent?.averageScore;

    return Column(children: [
      // Rank & points hero
      AppCard(
        child: Column(children: [
          Row(children: [
            Expanded(
              child: StatTile(
                label: 'Overall rank',
                value: Fmt.rank(entry.overallRank),
                icon: Icons.public_rounded,
              ),
            ),
            if (rankDelta != 0)
              Row(children: [
                RankChange(rankDelta),
                Text(Fmt.compact(rankDelta.abs()),
                    style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: rankDelta > 0 ? c.success : c.danger)),
              ]),
          ]),
          const Divider(height: Gap.xl),
          Row(children: [
            Expanded(
                child: StatTile(
                    label: 'GW points',
                    value: '${entry.eventPoints}',
                    caption: avg == null ? null : 'Avg $avg')),
            Expanded(child: StatTile(label: 'GW rank', value: Fmt.rank(entry.eventRank))),
            Expanded(child: StatTile(label: 'Total points', value: Fmt.number(entry.overallPoints))),
          ]),
        ]),
      ),
      const SizedBox(height: Gap.m),
      Row(children: [
        Expanded(
          child: AppCard(
            child: StatTile(
              label: 'Team value',
              value: Fmt.price(myTeam?.transfers.value ?? entry.value),
              icon: Icons.account_balance_wallet_outlined,
            ),
          ),
        ),
        const SizedBox(width: Gap.m),
        Expanded(
          child: AppCard(
            child: StatTile(
              label: 'In the bank',
              value: Fmt.price(myTeam?.transfers.bank ?? entry.bank),
              icon: Icons.savings_outlined,
            ),
          ),
        ),
        const SizedBox(width: Gap.m),
        Expanded(
          child: AppCard(
            onTap: session.signedIn ? null : () => context.push('/connect'),
            child: StatTile(
              label: 'Free transfers',
              value: myTeam == null
                  ? '—'
                  : myTeam.transfers.unlimited
                      ? '∞'
                      : '${myTeam.transfers.freeRemaining}',
              caption: myTeam == null ? 'Sign in to view' : null,
              icon: Icons.swap_horiz_rounded,
            ),
          ),
        ),
      ]),
      const SizedBox(height: Gap.m),
      AppCard(
        onTap: () => context.go('/team'),
        child: Row(children: [
          Expanded(
            child: StatTile(
              label: 'Captain',
              value: playerName(captain?.element),
              icon: Icons.copyright_rounded,
            ),
          ),
          const SizedBox(width: Gap.s),
          Expanded(
            child: StatTile(
              label: 'Vice-captain',
              value: playerName(vice?.element),
              icon: Icons.verified_outlined,
            ),
          ),
          const SizedBox(width: Gap.s),
          Expanded(
            child: StatTile(
              label: 'Active chip',
              value: Fmt.chipName(squad?.activeChip),
              icon: Icons.bolt_rounded,
            ),
          ),
        ]),
      ),
      if (history != null && history.current.isNotEmpty) ...[
        const SectionHeader('Points progression',
            subtitle: 'Your gameweek points vs the global average'),
        AppCard(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: Column(children: [
            TrendChart(
              series: [
                ChartSeries('You', [
                  for (final h in history.current) (h.event.toDouble(), h.points.toDouble())
                ], Theme.of(context).colorScheme.primary, fill: true),
                ChartSeries('Average', [
                  for (final h in history.current)
                    if (bootstrap.eventById(h.event) != null)
                      (h.event.toDouble(), bootstrap.eventById(h.event)!.averageScore.toDouble())
                ], c.muted, dashed: true),
              ],
            ),
            const SizedBox(height: Gap.s),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Legend(color: Theme.of(context).colorScheme.primary, label: 'You'),
              const SizedBox(width: Gap.l),
              _Legend(color: c.muted, label: 'Average'),
            ]),
          ]),
        ),
        const SectionHeader('Latest gameweek'),
        _LatestGw(history: history, last: last, bootstrap: bootstrap),
      ],
      if (squad != null && squad.picks.isNotEmpty) ...[
        SectionHeader(
          squad.isUpcoming ? 'Your squad · current form' : 'Your players this gameweek',
          action: 'My Team',
          onAction: () => context.go('/team'),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(children: [
            for (final p in ([...squad.picks]
                  ..sort((a, b) => (bootstrap.player(b.element)?.eventPoints ?? 0)
                      .compareTo(bootstrap.player(a.element)?.eventPoints ?? 0)))
                .take(5))
              _PlayerPointsRow(
                bootstrap: bootstrap,
                elementId: p.element,
                captain: p.isCaptain,
              ),
          ]),
        ),
      ],
    ]);
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 12, height: 3, color: color),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(fontSize: 12, color: AppColors.of(context).muted)),
      ]);
}

class _LatestGw extends StatelessWidget {
  const _LatestGw({required this.history, required this.last, required this.bootstrap});
  final EntryHistory history;
  final GwHistory? last;
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context) {
    final l = last;
    if (l == null) return const SizedBox.shrink();
    final ev = bootstrap.eventById(l.event);
    final c = AppColors.of(context);
    final diff = ev == null ? null : l.points - ev.averageScore;
    return AppCard(
      onTap: () => context.push('/history'),
      child: Column(children: [
        Row(children: [
          Text(ev?.name ?? 'GW ${l.event}', style: Theme.of(context).textTheme.titleMedium),
          const Spacer(),
          if (diff != null)
            Pill('${Fmt.signed(diff)} vs avg',
                color: (diff >= 0 ? c.success : c.danger).withValues(alpha: 0.14),
                textColor: diff >= 0 ? c.success : c.danger),
        ]),
        const SizedBox(height: Gap.m),
        Row(children: [
          Expanded(child: StatTile(label: 'Points', value: '${l.points}')),
          Expanded(child: StatTile(label: 'Bench', value: '${l.pointsOnBench}')),
          Expanded(child: StatTile(label: 'Transfers', value: '${l.transfers}')),
          Expanded(
              child: StatTile(
                  label: 'Hits',
                  value: l.transfersCost == 0 ? '0' : '-${l.transfersCost}',
                  valueColor: l.transfersCost > 0 ? c.danger : null)),
        ]),
        if (ev != null) ...[
          const SizedBox(height: Gap.m),
          Row(children: [
            Icon(Icons.emoji_events_outlined, size: 16, color: c.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Highest ${ev.highestScore} · Top player ${bootstrap.player(ev.topElement ?? -1)?.webName ?? '—'} (${ev.topElementPoints})',
                style: TextStyle(fontSize: 12.5, color: c.muted),
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _PlayerPointsRow extends StatelessWidget {
  const _PlayerPointsRow({required this.bootstrap, required this.elementId, required this.captain});
  final Bootstrap bootstrap;
  final int elementId;
  final bool captain;

  @override
  Widget build(BuildContext context) {
    final p = bootstrap.player(elementId);
    if (p == null) return const SizedBox.shrink();
    final c = AppColors.of(context);
    return ListTile(
      dense: true,
      onTap: () => context.push('/player/${p.id}'),
      leading: TeamBadge(bootstrap.teamShort(p.teamId), size: 32),
      title: Row(children: [
        Flexible(child: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w700))),
        if (captain) ...[const SizedBox(width: 6), const Pill('C', dense: true)],
      ]),
      subtitle: Text('${bootstrap.positionShort(p.positionId)} · ${Fmt.price(p.nowCost)} · form ${Fmt.dec(p.form)}',
          style: TextStyle(color: c.muted, fontSize: 12)),
      trailing: Text('${p.eventPoints}',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w900)),
    );
  }
}

class _QuickGrid extends StatelessWidget {
  const _QuickGrid();

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, VoidCallback)>[
      (Icons.swap_horiz_rounded, 'Transfers', () => context.go('/transfers')),
      (Icons.format_list_numbered_rounded, 'PL table', () => context.push('/table')),
      (Icons.bolt_rounded, 'Chips', () => context.push('/chips')),
      (Icons.sensors_rounded, 'Points', () => context.push('/live')),
      (Icons.emoji_events_rounded, 'Leagues', () => context.push('/leagues')),
      (Icons.insights_rounded, 'Statistics', () => context.push('/stats')),
    ];
    final scheme = Theme.of(context).colorScheme;
    return GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: Gap.m,
      crossAxisSpacing: Gap.m,
      childAspectRatio: 1.15,
      children: [
        for (final it in items)
          AppCard(
            padding: const EdgeInsets.all(Gap.s),
            onTap: it.$3,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(it.$1, color: scheme.primary),
              ),
              const SizedBox(height: 8),
              Text(it.$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
            ),
          ),
      ],
    );
  }
}

/// Global gameweek facts (works without an account).
class _GameweekSummary extends StatelessWidget {
  const _GameweekSummary({required this.bootstrap});
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context) {
    final ev = bootstrap.currentEvent;
    if (ev == null) return const SizedBox.shrink();
    String name(int? id) => id == null ? '—' : (bootstrap.player(id)?.webName ?? '—');
    return Column(children: [
      SectionHeader('${ev.name} overview',
          subtitle: ev.finished ? 'Final' : 'In progress — provisional'),
      AppCard(
        child: Column(children: [
          Row(children: [
            Expanded(child: StatTile(label: 'Average', value: '${ev.averageScore}')),
            Expanded(child: StatTile(label: 'Highest', value: '${ev.highestScore}')),
            Expanded(child: StatTile(label: 'Transfers', value: Fmt.compact(ev.transfersMade))),
          ]),
          const Divider(height: Gap.xl),
          Row(children: [
            Expanded(child: StatTile(label: 'Most captained', value: name(ev.mostCaptained))),
            Expanded(child: StatTile(label: 'Most selected', value: name(ev.mostSelected))),
            Expanded(
                child: StatTile(
                    label: 'Top player',
                    value: name(ev.topElement),
                    caption: '${ev.topElementPoints} pts')),
          ]),
        ]),
      ),
    ]);
  }
}
