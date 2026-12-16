import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/app_config.dart';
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
import '../../ui/widgets/official_images.dart';
import '../../ui/widgets/pop.dart';
import '../../ui/widgets/shirt.dart';
import '../chips/chips_screen.dart';
import '../../ui/widgets/states.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        top: false,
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
    final next = bootstrap.nextEvent;
    Widget pad(Widget w) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), child: w);
    return ListView(
      padding: const EdgeInsets.only(bottom: Gap.xxl),
      children: [
        _TopBand(bootstrap: bootstrap, entry: entry.value?.data),
        Transform.translate(
          offset: const Offset(0, -12),
          child: TapeBanner(items: [
            (next == null ? 'Season' : 'GW${next.id} deadline', () => context.go('/team')),
            ('Squad', () => context.go('/team')),
            ('Transfers', () => context.go('/transfers')),
            ('Chips', () => context.push('/chips')),
            ('Live', () => context.push('/live')),
            ('Points', () => context.push('/history')),
          ]),
        ),
        if (offline) pad(OfflineBanner(fetchedAt: fetchedAt)),
        if (!session.hasManager)
          pad(const _ConnectCard())
        else
          entry.when(
            data: (e) => e == null
                ? const SizedBox.shrink()
                : _ManagerSection(entry: e.data, bootstrap: bootstrap),
            loading: () => pad(const Shimmering(child: SkeletonBox(height: 220, radius: Gap.radius))),
            error: (err, _) => pad(AppCard(
              child: ErrorView(
                error: err,
                compact: true,
                onRetry: () => ref.invalidate(myEntryProvider),
              ),
            )),
          ),
        pad(const SectionHeader('Quick access')),
        pad(const _QuickGrid()),
        pad(_GameweekSummary(bootstrap: bootstrap)),
        const SizedBox(height: Gap.l),
        Center(child: FreshnessBadge(fetchedAt: fetchedAt, offline: offline)),
      ],
    );
  }
}

/// Brand-coloured band with the manager header and the deadline card.
class _TopBand extends StatelessWidget {
  const _TopBand({required this.bootstrap, this.entry});
  final Bootstrap bootstrap;
  final Entry? entry;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      decoration: BoxDecoration(
        color: c.band,
        border: Border(bottom: BorderSide(color: c.ink, width: Gap.stroke)),
      ),
      child: CustomPaint(
        painter: GridPatternPainter(color: c.onBand.withValues(alpha: 0.07), step: 26),
        child: Padding(
          padding: EdgeInsets.fromLTRB(Gap.page, top + Gap.s, Gap.page, Gap.xl + 6),
          child: Column(children: [
            _Header(entry: entry, bootstrap: bootstrap),
            const SizedBox(height: Gap.l),
            _DeadlineCard(bootstrap: bootstrap),
          ]),
        ),
      ),
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({this.entry, required this.bootstrap});
  final Entry? entry;
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final e = entry;
    final accounts = ref.watch(sessionProvider.select((s) => s.accounts.length));
    final tier = rankTier(e?.overallRank, bootstrap.totalManagers);
    final fav = e?.favouriteTeam;
    final name = e?.managerName.isNotEmpty == true ? e!.managerName : 'Welcome';
    Widget iconBtn(IconData icon, String tip, VoidCallback onTap, {Key? key}) => Padding(
          padding: const EdgeInsets.only(left: 6),
          child: Material(
            color: c.card,
            shape: AppTheme.popShape(c.ink, radius: 12),
            child: InkWell(
              key: key,
              customBorder: AppTheme.popShape(c.ink, radius: 12),
              onTap: onTap,
              child: Tooltip(
                message: tip,
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Icon(icon, size: 20, color: Theme.of(context).colorScheme.onSurface),
                ),
              ),
            ),
          ),
        );
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(
        child: InkWell(
          key: const Key('home_account_switcher'),
          borderRadius: BorderRadius.circular(Gap.radius),
          onTap: accounts == 0 ? () => context.push('/connect') : () => showAccountSwitcher(context),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Stack(clipBehavior: Clip.none, children: [
              if (e != null)
                InitialsAvatar(e.initials, seed: '${e.id}', size: 54)
              else
                const BrandMark(size: 50),
              const Positioned(right: -14, top: -8, child: Sparkles(size: 13)),
            ]),
            const SizedBox(width: Gap.m + 2),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: StrokeText(name.toUpperCase(), size: 24, strokeWidth: 4.5),
                    ),
                  ),
                  if (accounts > 1)
                    Icon(Icons.unfold_more_rounded, color: c.onBand, size: 20),
                ]),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Sticker(e?.teamName ?? AppConfig.shortName, size: 11.5),
                  if (tier != null)
                    Sticker(tier, icon: Icons.star_rounded, size: 9.5, tilt: 0.03,
                        color: c.card, textColor: Theme.of(context).colorScheme.onSurface),
                  if (fav != null && bootstrap.team(fav) != null)
                    TeamBadge(bootstrap.teamShort(fav), size: 26),
                ]),
              ]),
            ),
          ]),
        ),
      ),
      iconBtn(Icons.search_rounded, 'Search players', () => context.push('/players'),
          key: const Key('home_search')),
      iconBtn(Icons.settings_rounded, 'Settings', () => context.push('/settings'),
          key: const Key('home_settings')),
    ]);
  }
}

class _DeadlineCard extends StatelessWidget {
  const _DeadlineCard({required this.bootstrap});
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final next = bootstrap.nextEvent;
    final current = bootstrap.currentEvent;
    final deep = Color.lerp(c.band, Colors.black, 0.28)!;
    return AppCard(
      color: deep,
      padding: EdgeInsets.zero,
      child: CustomPaint(
        painter: GridPatternPainter(color: Colors.white.withValues(alpha: 0.08), step: 18),
        child: Padding(
          padding: const EdgeInsets.all(Gap.l),
          child: next == null || next.deadline == null
              ? Row(children: [
                  const Icon(Icons.flag_rounded, color: Colors.white),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: StrokeText(
                      current == null ? 'SEASON STARTING SOON' : 'SEASON COMPLETE',
                      size: 20,
                    ),
                  ),
                ])
              : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: StrokeText('${next.name} deadline'.toUpperCase(),
                            size: 18, shadow: false, strokeWidth: 3.5),
                      ),
                    ),
                    if (bootstrap.isGameweekLive)
                      Sticker('GW${current!.id} live', icon: Icons.sensors_rounded,
                          size: 10, color: c.danger, textColor: Colors.white),
                  ]),
                  const SizedBox(height: Gap.s),
                  Countdown(
                    target: next.deadline!,
                    builder: (context, r, text) => FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: StrokeText(
                        text.toUpperCase(),
                        key: const Key('deadline_countdown'),
                        size: 38,
                        fill: c.highlight,
                        strokeWidth: 5,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(children: [
                    Icon(Icons.event_rounded, size: 15, color: Colors.white.withValues(alpha: 0.85)),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(Fmt.kickoff(next.deadline),
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800)),
                    ),
                  ]),
                  const SizedBox(height: Gap.m),
                  PopButton(
                    key: const Key('home_manage_team'),
                    label: 'Manage team',
                    onPressed: () => context.go('/team'),
                  ),
                ]),
        ),
      ),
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
        const Sticker('Connect your team', icon: Icons.link_rounded, size: 13),
        const SizedBox(height: Gap.m),
        Text(
          'Link your Manager ID to see your rank, points, squad, leagues and history here.',
          style: t.bodyMedium?.copyWith(color: c.muted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: Gap.m),
        PopButton(
          key: const Key('home_connect'),
          label: 'Connect',
          onPressed: () => context.push('/connect'),
        ),
      ]),
    );
  }
}

/// Rank tier derived from the official overall rank. Returns null when the
/// rank does not place the manager in a notable bracket.
String? rankTier(int? rank, int totalManagers) {
  if (rank == null || rank <= 0) return null;
  if (rank <= 10000) return 'Elite manager';
  if (rank <= 100000) return 'Top 100K';
  if (totalManagers <= 0) return null;
  final pct = rank / totalManagers * 100;
  if (pct <= 1) return 'Top 1%';
  if (pct <= 5) return 'Top 5%';
  if (pct <= 10) return 'Top 10%';
  if (pct <= 25) return 'Top 25%';
  return null;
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
    final avg = bootstrap.currentEvent?.averageScore;
    Widget pad(Widget w) =>
        Padding(padding: const EdgeInsets.symmetric(horizontal: Gap.page), child: w);

    final rows = buildChipRows(bootstrap: bootstrap, history: history, myTeam: myTeam);
    final remaining = <String>{
      for (final r in rows)
        if (r.availability == ChipAvailability.available) Fmt.chipName(r.def.name)
    }.toList();
    final active = squad?.activeChip;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      // Overall rank hero
      pad(AppCard(
        key: const Key('home_rank_card'),
        onTap: () => context.push('/history'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child: Text('OVERALL RANK',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w900, letterSpacing: 0.5)),
            ),
            Icon(Icons.public_rounded, color: c.muted, size: 20),
          ]),
          const SizedBox(height: Gap.xs),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: StrokeText(Fmt.rank(entry.overallRank),
                size: 44, fill: c.band, stroke: c.ink, strokeWidth: 4),
          ),
          if (rankDelta != 0) ...[
            const SizedBox(height: Gap.s),
            Sticker(
              '${rankDelta > 0 ? '▲ +' : '▼ −'}${Fmt.compact(rankDelta.abs())} • '
              '${rankDelta > 0 ? 'Rank climber' : 'Rank drop'}',
              tilt: 0,
              color: rankDelta > 0 ? c.highlight : c.danger,
              textColor: rankDelta > 0 ? c.onHighlight : Colors.white,
              size: 11.5,
            ),
          ],
          const SizedBox(height: Gap.l),
          Row(children: [
            Expanded(
              child: _MiniStat(
                label: 'GW points',
                value: '${entry.eventPoints}',
                trailing: avg == null ? null : Sticker('Avg $avg', tilt: 0.04, size: 9.5),
              ),
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: _MiniStat(
                label: 'GW rank',
                value: Fmt.compact(entry.eventRank),
                trailing: Icon(Icons.leaderboard_rounded,
                    color: Theme.of(context).colorScheme.primary, size: 20),
              ),
            ),
            const SizedBox(width: Gap.s),
            Expanded(
              child: _MiniStat(
                label: 'Total pts',
                value: Fmt.number(entry.overallPoints),
                trailing: Icon(Icons.emoji_events_rounded, color: c.warning, size: 20),
              ),
            ),
          ]),
        ]),
      )),
      const SizedBox(height: Gap.s),
      pad(Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: _ValueCard(
            label: 'Team value',
            value: Fmt.price(myTeam?.transfers.value ?? entry.value),
            icon: Icons.payments_rounded,
          ),
        ),
        const SizedBox(width: Gap.s),
        Expanded(
          child: _ValueCard(
            key: const Key('home_bank'),
            label: 'In the bank',
            value: Fmt.price(myTeam?.transfers.bank ?? entry.bank),
            action: 'Spend',
            onTap: () => context.go('/transfers'),
          ),
        ),
        const SizedBox(width: Gap.s),
        Expanded(
          child: _ValueCard(
            label: 'Free transfers',
            onTap: session.signedIn ? () => context.go('/transfers') : () => context.push('/connect'),
            big: myTeam == null
                ? '—'
                : myTeam.transfers.unlimited
                    ? '∞'
                    : '${myTeam.transfers.freeRemaining}',
            caption: myTeam == null ? 'Sign in' : null,
          ),
        ),
      ])),
      const SizedBox(height: Gap.l),
      // Captains & chips band
      Container(
        decoration: BoxDecoration(
          color: c.band,
          border: Border.symmetric(horizontal: BorderSide(color: c.ink, width: Gap.stroke)),
        ),
        child: CustomPaint(
          painter: GridPatternPainter(color: c.onBand.withValues(alpha: 0.07), step: 26),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.l, Gap.page, Gap.l),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Center(
                  child: Sticker('Captains & chips',
                      icon: Icons.star_rounded,
                      iconAfter: Icons.star_rounded,
                      size: 14,
                      tilt: -0.02)),
              const SizedBox(height: Gap.l),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: _CaptainCard(
                    bootstrap: bootstrap,
                    elementId: squad?.picks.where((p) => p.isCaptain).firstOrNull?.element,
                    vice: false,
                    multiplier: active == '3xc' ? 3 : 2,
                  ),
                ),
                const SizedBox(width: Gap.m),
                Expanded(
                  child: _CaptainCard(
                    bootstrap: bootstrap,
                    elementId: squad?.picks.where((p) => p.isViceCaptain).firstOrNull?.element,
                    vice: true,
                    multiplier: 1,
                  ),
                ),
              ]),
              const SizedBox(height: Gap.s),
              AppCard(
                key: const Key('home_chips'),
                onTap: () => context.push('/chips'),
                padding: const EdgeInsets.all(Gap.m),
                child: Row(children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.highlight,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: c.ink, width: 2),
                    ),
                    child: Icon(Icons.bolt_rounded, color: c.onHighlight),
                  ),
                  const SizedBox(width: Gap.m),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('ACTIVE CHIP: ${Fmt.chipName(active).toUpperCase()}',
                          style: const TextStyle(fontFamily: AppFonts.display, fontSize: 14)),
                      const SizedBox(height: 4),
                      Text(
                        remaining.isEmpty
                            ? (history == null ? 'Chip status loading…' : 'No chips left in this half')
                            : remaining.map((n) => '[ ${n.toUpperCase()} ]').join(' '),
                        style: TextStyle(
                            fontSize: 11.5, fontWeight: FontWeight.w800, color: c.muted, height: 1.4),
                      ),
                    ]),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ]),
              ),
            ]),
          ),
        ),
      ),
      if (history != null && history.current.isNotEmpty) ...[
        pad(const SectionHeader('Points progression',
            subtitle: 'Your gameweek points vs the global average')),
        pad(AppCard(
          color: c.band,
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.l, Gap.l, Gap.s),
          child: Column(children: [
            TrendChart(
              labelColor: c.onBand.withValues(alpha: 0.85),
              gridColor: c.onBand.withValues(alpha: 0.14),
              showDots: history.current.length <= 20,
              series: [
                ChartSeries('You', [
                  for (final h in history.current) (h.event.toDouble(), h.points.toDouble())
                ], c.highlight, fill: true),
                ChartSeries('Average', [
                  for (final h in history.current)
                    if (bootstrap.eventById(h.event) != null)
                      (h.event.toDouble(), bootstrap.eventById(h.event)!.averageScore.toDouble())
                ], c.onBand.withValues(alpha: 0.7), dashed: true),
              ],
            ),
            const SizedBox(height: Gap.s),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _Legend(color: c.highlight, label: 'You', textColor: c.onBand),
              const SizedBox(width: Gap.l),
              _Legend(color: c.onBand.withValues(alpha: 0.7), label: 'Average', textColor: c.onBand),
            ]),
          ]),
        )),
        pad(const SectionHeader('Latest gameweek')),
        pad(_LatestGw(history: history, last: last, bootstrap: bootstrap)),
      ],
      if (squad != null && squad.picks.isNotEmpty) ...[
        pad(SectionHeader(
          squad.isUpcoming ? 'Your squad · current form' : 'Your players this gameweek',
          action: 'My Team',
          onAction: () => context.go('/team'),
        )),
        pad(AppCard(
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
        )),
      ],
    ]);
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value, this.trailing});
  final String label;
  final String value;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.s, Gap.s + 2),
      decoration: BoxDecoration(
        color: c.page,
        borderRadius: BorderRadius.circular(Gap.radiusS),
        border: Border.all(color: c.ink, width: 2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: c.muted)),
          ),
        ]),
        const SizedBox(height: 4),
        SizedBox(
          height: 30,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(value,
                  style: const TextStyle(fontFamily: AppFonts.display, fontSize: 22, height: 1.1)),
              if (trailing != null) ...[const SizedBox(width: 5), trailing!],
            ]),
          ),
        ),
      ]),
    );
  }
}

class _ValueCard extends StatelessWidget {
  const _ValueCard({
    super.key,
    required this.label,
    this.value,
    this.icon,
    this.action,
    this.onTap,
    this.big,
    this.caption,
  });
  final String label;
  final String? value;
  final IconData? icon;
  final String? action;
  final VoidCallback? onTap;
  final String? big;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.m),
      child: SizedBox(
        height: 74,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: c.muted)),
          const Spacer(),
          if (big != null)
            Row(children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.highlight,
                  border: Border.all(color: c.ink, width: 2.2),
                ),
                child: Text(big!,
                    style: TextStyle(
                        fontFamily: AppFonts.display, fontSize: 18, color: c.onHighlight)),
              ),
              if (caption != null) ...[
                const SizedBox(width: 6),
                Flexible(
                  child: Text(caption!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted)),
                ),
              ],
            ])
          else
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value ?? '—',
                  style: const TextStyle(fontFamily: AppFonts.display, fontSize: 19)),
            ),
          const SizedBox(height: 4),
          if (action != null)
            Text('${action!.toUpperCase()} →',
                style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.primary,
                    letterSpacing: 0.3))
          else if (icon != null)
            Icon(icon, size: 18, color: c.success),
        ]),
      ),
    );
  }
}

class _CaptainCard extends StatelessWidget {
  const _CaptainCard({
    required this.bootstrap,
    required this.elementId,
    required this.vice,
    required this.multiplier,
  });
  final Bootstrap bootstrap;
  final int? elementId;
  final bool vice;
  final int multiplier;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = elementId == null ? null : bootstrap.player(elementId!);
    final team = p == null ? '' : bootstrap.teamShort(p.teamId);
    return AppCard(
      key: Key(vice ? 'home_vice' : 'home_captain'),
      padding: EdgeInsets.zero,
      onTap: p == null ? () => context.go('/team') : () => context.push('/player/${p.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(children: [
          Container(
            height: 104,
            color: c.highlight.withValues(alpha: 0.35),
            alignment: Alignment.bottomCenter,
            child: p == null
                ? Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Icon(Icons.person_rounded, size: 52, color: c.muted),
                  )
                : PlayerPhoto(
                    playerCode: p.code,
                    tint: Colors.transparent,
                    size: 100,
                    radius: 0,
                    fallback: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Shirt(teamShort: team, goalkeeper: p.positionId == 1, size: 72),
                    ),
                  ),
          ),
          Positioned(
            left: 8,
            top: 8,
            child: Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: vice ? c.card : c.highlight,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: c.ink, width: 2),
              ),
              child: Text(vice ? 'V' : 'C',
                  style: TextStyle(
                      fontFamily: AppFonts.display,
                      fontSize: 15,
                      color: vice ? Theme.of(context).colorScheme.onSurface : c.onHighlight)),
            ),
          ),
          if (p != null)
            Positioned(right: 8, top: 8, child: TeamBadge(team, size: 24)),
        ]),
        Container(height: 2, color: c.ink),
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.s, Gap.s, Gap.s, Gap.m),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Sticker(vice ? 'Vice-captain' : 'Captain • x$multiplier',
                size: 9.5, tilt: 0, shadow: false,
                color: vice ? c.card : c.highlight,
                textColor: vice ? Theme.of(context).colorScheme.onSurface : null),
            const SizedBox(height: 6),
            Text((p?.webName ?? '—').toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontFamily: AppFonts.display, fontSize: 15)),
            Text(
                p == null
                    ? 'Not picked'
                    : '${bootstrap.positionShort(p.positionId)} · ${Fmt.price(p.nowCost)} · ${p.eventPoints} pts',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label, this.textColor});
  final Color color;
  final String label;
  final Color? textColor;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 4, color: color),
        const SizedBox(width: 6),
        Text(label.toUpperCase(),
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: textColor ?? AppColors.of(context).muted)),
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
          Expanded(
            child: Text(ev?.name ?? 'GW ${l.event}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium),
          ),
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
      (Icons.emoji_events_rounded, 'Leagues', () => context.go('/leagues')),
      (Icons.insights_rounded, 'Statistics', () => context.push('/stats')),
      (Icons.trending_up_rounded, 'Prices', () => context.push('/prices')),
      (Icons.healing_rounded, 'Injuries', () => context.push('/injuries')),
      (Icons.event_note_rounded, 'GW summary', () => context.push('/gameweek')),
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
        key: const Key('home_gw_overview'),
        onTap: () => context.push('/gameweek'),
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
          const SizedBox(height: Gap.s),
          Align(
            alignment: Alignment.centerRight,
            child: Text('Full summary, Team of the Week & all weeks →',
                style: TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w800, color: Theme.of(context).colorScheme.primary)),
          ),
        ]),
      ),
    ]);
  }
}
