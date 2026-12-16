import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_widgets.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/live.dart';
import '../../domain/bonus.dart';
import '../../domain/live_points.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../state/settings.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
import '../../ui/widgets/states.dart';
import '../fixtures/fixtures_screen.dart';
import '../players/player_gw_sheet.dart';

/// Live gameweek. Wrapped in [ProtectedFlow]: no full-screen ads while the
/// user follows live matches.
class LiveScreen extends ConsumerWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return ProtectedFlow(
      child: Scaffold(
        appBar: AppBar(title: const Text('Live gameweek')),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (b) {
            final gw = b.data.currentGw;
            if (gw == null) {
              return const EmptyView(
                icon: Icons.sports_soccer_rounded,
                title: 'Season not started',
                message: 'Live points appear here once Gameweek 1 kicks off.',
              );
            }
            return _LiveBody(bootstrap: b.data, gw: gw);
          },
        ),
      ),
    );
  }
}

class _LiveBody extends ConsumerStatefulWidget {
  const _LiveBody({required this.bootstrap, required this.gw});
  final Bootstrap bootstrap;
  final int gw;

  @override
  ConsumerState<_LiveBody> createState() => _LiveBodyState();
}

class _LiveBodyState extends ConsumerState<_LiveBody> {
  Timer? _timer;
  bool _pitch = true;

  @override
  void initState() {
    super.initState();
    _setupTimer();
  }

  void _setupTimer() {
    _timer?.cancel();
    final s = ref.read(settingsProvider);
    if (!s.autoRefreshLive) return;
    // Data saver never polls more often than every 2 minutes.
    final seconds = s.dataSaver ? s.liveRefreshSeconds.clamp(120, 600) : s.liveRefreshSeconds.clamp(30, 600);
    _timer = Timer.periodic(Duration(seconds: seconds), (_) {
      final fixtures = ref.read(fixturesProvider).value?.data ?? const <Fixture>[];
      final anyLive = fixtures.any((f) => f.event == widget.gw && f.isLive);
      // Only poll while matches are in progress — no wasted requests.
      if (anyLive && mounted) Refresh.live(ref, widget.gw);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = ref.watch(liveProvider(widget.gw));
    final fixtures = ref.watch(fixturesProvider);
    final session = ref.watch(sessionProvider);
    final b = widget.bootstrap;
    final ev = b.eventById(widget.gw);
    return AsyncView(
      value: live,
      onRetry: () => ref.invalidate(liveProvider(widget.gw)),
      data: (l) {
        final allFixtures = fixtures.value?.data ?? const <Fixture>[];
        final gwFixtures = allFixtures.where((f) => f.event == widget.gw).toList()
          ..sort((a, x) => (a.kickoff ?? DateTime(2100)).compareTo(x.kickoff ?? DateTime(2100)));
        final anyLive = gwFixtures.any((f) => f.isLive);
        return RefreshIndicator(
          onRefresh: () => Refresh.live(ref, widget.gw),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
            children: [
              if (l.offline) OfflineBanner(fetchedAt: l.fetchedAt),
              Row(children: [
                Text(ev?.name ?? 'GW ${widget.gw}', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(width: Gap.s),
                if (anyLive)
                  const _LiveDot()
                else
                  Pill(ev?.finished == true ? 'Final' : 'Provisional',
                      dense: true,
                      color: AppColors.of(context).muted.withValues(alpha: 0.15),
                      textColor: AppColors.of(context).muted),
                const Spacer(),
                FreshnessBadge(fetchedAt: l.fetchedAt, offline: l.offline),
              ]),
              const SizedBox(height: Gap.m),
              if (session.hasManager)
                _MyLiveTeam(
                  bootstrap: b,
                  gw: widget.gw,
                  live: l.data,
                  fixtures: gwFixtures,
                  pitch: _pitch,
                  onToggle: (v) => setState(() => _pitch = v),
                )
              else
                AppCard(
                  child: Row(children: [
                    const Icon(Icons.link_rounded),
                    const SizedBox(width: Gap.m),
                    const Expanded(child: Text('Connect your team to see your live points.')),
                    TextButton(onPressed: () => context.push('/connect'), child: const Text('Connect')),
                  ]),
                ),
              _TopPerformers(bootstrap: b, live: l.data, fixtures: gwFixtures),
              const SectionHeader('Matches'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (var i = 0; i < gwFixtures.length; i++) ...[
                    if (i > 0) const Divider(indent: Gap.l, endIndent: Gap.l),
                    FixtureRow(bootstrap: b, fixture: gwFixtures[i]),
                  ],
                ]),
              ),
              const SizedBox(height: Gap.m),
              const DataSourceNote(
                text: 'Live points, bonus and auto-subs are provisional until FPL confirms them after the final match of the day. '
                    'Projected bonus and estimated auto-subs are calculated by this app. Live rank estimates are not shown because no reliable public data exists — your official rank updates after the gameweek.',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _LiveDot extends StatefulWidget {
  const _LiveDot();
  @override
  State<_LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<_LiveDot> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final red = AppColors.of(context).danger;
    return FadeTransition(
      opacity: Tween(begin: 0.4, end: 1.0).animate(_c),
      child: Pill('LIVE', icon: Icons.circle, color: red.withValues(alpha: 0.15), textColor: red, dense: true),
    );
  }
}

class _MyLiveTeam extends ConsumerWidget {
  const _MyLiveTeam({
    required this.bootstrap,
    required this.gw,
    required this.live,
    required this.fixtures,
    required this.pitch,
    required this.onToggle,
  });

  final Bootstrap bootstrap;
  final int gw;
  final LiveEvent live;
  final List<Fixture> fixtures;
  final bool pitch;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(sessionProvider).managerId!;
    final picks = ref.watch(picksProvider((entry: id, gw: gw)));
    final c = AppColors.of(context);
    return picks.when(
      loading: () => const Shimmering(child: SkeletonBox(height: 300, radius: Gap.radius)),
      error: (e, _) => AppCard(
          child: ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(picksProvider))),
      data: (p) {
        final calc = LivePointsCalculator(bootstrap, live, fixtures);
        final score = calc.score(p.data);
        final bonus = projectBonusForFixtures(fixtures.where((f) => f.started));
        final rowsById = {for (final r in score.rows) r.pick.element: r};
        final official = p.data.history?.points;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          AppCard(
            child: Column(children: [
              Row(children: [
                Expanded(
                  child: StatTile(
                    label: 'Live points',
                    value: '${score.netTotal}',
                    caption: score.transferCost > 0 ? 'incl. -${score.transferCost} hit' : 'provisional',
                    calculated: true,
                  ),
                ),
                Expanded(child: StatTile(label: 'Official', value: official == null ? '—' : '$official', caption: 'from FPL')),
                Expanded(child: StatTile(label: 'Captain', value: '${score.captainPoints}', calculated: true)),
              ]),
              const Divider(height: Gap.xl),
              Row(children: [
                Expanded(child: StatTile(label: 'Playing now', value: '${score.playersPlaying}')),
                Expanded(child: StatTile(label: 'Yet to play', value: '${score.playersYetToPlay}')),
                Expanded(child: StatTile(label: 'Bench pts', value: '${score.benchPoints}')),
              ]),
              if (p.data.activeChip != null) ...[
                const SizedBox(height: Gap.m),
                Pill('${Fmt.chipName(p.data.activeChip)} active', icon: Icons.bolt_rounded),
              ],
              if (score.autoSubsEstimated) ...[
                const SizedBox(height: Gap.m),
                Row(children: [
                  Icon(Icons.swap_vert_rounded, size: 16, color: c.warning),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('Includes estimated automatic substitutions.',
                        style: TextStyle(fontSize: 12, color: c.warning, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ],
            ]),
          ),
          const SizedBox(height: Gap.m),
          Align(
            alignment: Alignment.centerRight,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: true, icon: Icon(Icons.stadium_rounded), label: Text('Pitch')),
                ButtonSegment(value: false, icon: Icon(Icons.view_list_rounded), label: Text('Stats')),
              ],
              selected: {pitch},
              onSelectionChanged: (v) => onToggle(v.first),
            ),
          ),
          const SizedBox(height: Gap.m),
          if (pitch)
            PitchView(
              bootstrap: bootstrap,
              picks: p.data.picks,
              label: (pick, player) {
                final r = rowsById[pick.element];
                final pts = r == null ? 0 : (r.effectiveMultiplier == 0 ? r.points : r.contribution);
                final st = r?.state;
                return (
                  top: switch (st) {
                    PlayerLiveState.playing => "▶ ${r?.live?.minutes ?? 0}'",
                    PlayerLiveState.notStarted => 'yet to play',
                    PlayerLiveState.didNotPlay => 'no minutes',
                    _ => '',
                  },
                  bottom: '$pts pts',
                  bottomColor: st == PlayerLiveState.playing ? c.success : null,
                );
              },
              badges: (pick) {
                final r = rowsById[pick.element];
                if (r == null || !(r.autoSubbedIn || r.autoSubbedOut)) return null;
                return Icon(
                  r.autoSubbedIn ? Icons.arrow_circle_up_rounded : Icons.arrow_circle_down_rounded,
                  size: 16,
                  color: r.autoSubbedIn ? c.success : c.danger,
                );
              },
              onTap: (pick) {
                final r = rowsById[pick.element];
                showPlayerGwSheet(
                  context,
                  bootstrap: bootstrap,
                  playerId: pick.element,
                  gw: gw,
                  pick: PickContext(
                    multiplier: r?.effectiveMultiplier ?? pick.multiplier,
                    isCaptain: pick.isCaptain,
                    isViceCaptain: pick.isViceCaptain,
                    onBench: pick.isBench,
                    autoSubbedIn: r?.autoSubbedIn ?? false,
                    autoSubbedOut: r?.autoSubbedOut ?? false,
                  ),
                );
              },
            )
          else
            _StatsTable(bootstrap: bootstrap, score: score, bonus: bonus),
        ]);
      },
    );
  }
}

class _StatsTable extends StatelessWidget {
  const _StatsTable({required this.bootstrap, required this.score, required this.bonus});
  final Bootstrap bootstrap;
  final LiveTeamScore score;
  final Map<int, int> bonus;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final rows = [...score.rows]..sort((a, b) => a.pick.position.compareTo(b.pick.position));
    return AppCard(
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
            DataColumn(label: Text('PLAYER')),
            DataColumn(label: Text('PTS'), numeric: true),
            DataColumn(label: Text('MIN'), numeric: true),
            DataColumn(label: Text('G'), numeric: true),
            DataColumn(label: Text('A'), numeric: true),
            DataColumn(label: Text('CS'), numeric: true),
            DataColumn(label: Text('BPS'), numeric: true),
            DataColumn(label: Text('BON*'), numeric: true),
          ],
          rows: [
            for (final r in rows)
              DataRow(
                color: WidgetStatePropertyAll(r.effectiveMultiplier == 0 ? c.cardBorder.withValues(alpha: 0.35) : null),
                cells: [
                  DataCell(Row(children: [
                    Text(r.player?.webName ?? '—', style: const TextStyle(fontWeight: FontWeight.w700)),
                    if (r.pick.isCaptain) const Padding(padding: EdgeInsets.only(left: 4), child: Pill('C', dense: true)),
                    if (r.pick.isViceCaptain) const Padding(padding: EdgeInsets.only(left: 4), child: Pill('V', dense: true)),
                  ])),
                  DataCell(Text('${r.effectiveMultiplier == 0 ? r.points : r.contribution}',
                      style: const TextStyle(fontWeight: FontWeight.w900))),
                  DataCell(Text('${r.live?.minutes ?? 0}')),
                  DataCell(Text('${r.live?.goals ?? 0}')),
                  DataCell(Text('${r.live?.assists ?? 0}')),
                  DataCell(Text('${r.live?.cleanSheets ?? 0}')),
                  DataCell(Text('${r.live?.bps ?? 0}')),
                  DataCell(Text('${bonus[r.pick.element] ?? 0}')),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _TopPerformers extends StatelessWidget {
  const _TopPerformers({required this.bootstrap, required this.live, required this.fixtures});
  final Bootstrap bootstrap;
  final LiveEvent live;
  final List<Fixture> fixtures;

  @override
  Widget build(BuildContext context) {
    final top = live.elements.values.where((e) => e.minutes > 0).toList()
      ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    if (top.isEmpty) return const SizedBox.shrink();
    final c = AppColors.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHeader('Top performers'),
      SizedBox(
        height: 112,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final e in top.take(10))
              if (bootstrap.player(e.id) != null)
                Padding(
                  padding: const EdgeInsets.only(right: Gap.s),
                  child: SizedBox(
                    width: 118,
                    child: AppCard(
                      padding: const EdgeInsets.all(Gap.m),
                      onTap: () => context.push('/player/${e.id}'),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(bootstrap.player(e.id)!.webName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800)),
                        Text(bootstrap.teamShort(bootstrap.player(e.id)!.teamId),
                            style: TextStyle(fontSize: 11.5, color: c.muted)),
                        const Spacer(),
                        Text('${e.totalPoints} pts',
                            style: TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 18,
                                color: Theme.of(context).colorScheme.primary)),
                        Text('${e.goals}G ${e.assists}A · ${e.bonus}B',
                            style: TextStyle(fontSize: 11, color: c.muted)),
                      ]),
                    ),
                  ),
                ),
          ],
        ),
      ),
    ]);
  }
}
