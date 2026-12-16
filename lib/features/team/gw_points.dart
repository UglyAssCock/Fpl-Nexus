import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/live_points.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
import '../../ui/widgets/states.dart';
import '../players/player_gw_sheet.dart';

/// A manager's team and points for one gameweek, with a gameweek selector.
/// Tapping a player opens that player's points breakdown for the gameweek.
///
/// Returns a [Column] so it can sit inside an existing scroll view.
class GwPointsView extends ConsumerStatefulWidget {
  const GwPointsView({
    super.key,
    required this.bootstrap,
    required this.entryId,
    this.initialGw,
  });

  final Bootstrap bootstrap;
  final int entryId;
  final int? initialGw;

  @override
  ConsumerState<GwPointsView> createState() => _GwPointsViewState();
}

class _GwPointsViewState extends ConsumerState<GwPointsView> {
  int? _gw;

  /// Gameweeks this manager has a team for (falls back to 1..current).
  List<int> _gameweeks() {
    final h = ref.watch(historyProvider(widget.entryId)).value?.data;
    final played = h?.current.map((x) => x.event).toList() ?? const <int>[];
    if (played.isNotEmpty) return played..sort();
    final cur = widget.bootstrap.currentGw;
    return cur == null ? const [] : [for (var i = 1; i <= cur; i++) i];
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bootstrap;
    final gws = _gameweeks();
    if (gws.isEmpty) {
      return const EmptyView(
        icon: Icons.hourglass_empty_rounded,
        title: 'No points yet',
        message: 'Points appear here once the first gameweek deadline has passed.',
      );
    }
    final gw = _gw != null && gws.contains(_gw) ? _gw! : (gws.contains(widget.initialGw) ? widget.initialGw! : gws.last);
    final i = gws.indexOf(gw);
    final ev = b.eventById(gw);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: const EdgeInsets.symmetric(horizontal: Gap.xs, vertical: Gap.xs),
        child: Row(children: [
          IconButton(
            key: const Key('gw_points_prev'),
            tooltip: 'Previous gameweek',
            onPressed: i > 0 ? () => setState(() => _gw = gws[i - 1]) : null,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(Gap.radius),
              onTap: () => _pickGw(context, gws, gw),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.s),
                child: Column(children: [
                  Text(ev?.name ?? 'Gameweek $gw',
                      key: const Key('gw_points_title'),
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                  Text(ev == null ? '' : (ev.finished ? 'Final' : (ev.isCurrent ? 'In progress · provisional' : '')),
                      style: TextStyle(fontSize: 11.5, color: AppColors.of(context).muted)),
                ]),
              ),
            ),
          ),
          IconButton(
            key: const Key('gw_points_next'),
            tooltip: 'Next gameweek',
            onPressed: i < gws.length - 1 ? () => setState(() => _gw = gws[i + 1]) : null,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
      ),
      const SizedBox(height: Gap.m),
      _GwPointsBody(key: ValueKey('gwp-${widget.entryId}-$gw'), bootstrap: b, entryId: widget.entryId, gw: gw),
    ]);
  }

  Future<void> _pickGw(BuildContext context, List<int> gws, int current) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: Wrap(spacing: 6, runSpacing: 6, children: [
            for (final g in gws.reversed)
              ChoiceChip(
                key: Key('gw_points_pick_$g'),
                label: Text('GW$g'),
                selected: g == current,
                onSelected: (_) => Navigator.pop(ctx, g),
              ),
          ]),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _gw = picked);
  }
}

class _GwPointsBody extends ConsumerWidget {
  const _GwPointsBody({super.key, required this.bootstrap, required this.entryId, required this.gw});
  final Bootstrap bootstrap;
  final int entryId;
  final int gw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = bootstrap;
    final c = AppColors.of(context);
    final picks = ref.watch(picksProvider((entry: entryId, gw: gw)));
    final live = ref.watch(liveProvider(gw));
    final fixtures = (ref.watch(fixturesProvider).value?.data ?? const <Fixture>[])
        .where((f) => f.event == gw)
        .toList();
    const loading = Shimmering(child: SkeletonBox(height: 360, radius: Gap.radius));

    return picks.when(
      loading: () => loading,
      error: (e, _) => AppCard(
        child: ErrorView(
          error: e,
          compact: true,
          onRetry: () => ref.invalidate(picksProvider((entry: entryId, gw: gw))),
        ),
      ),
      data: (p) => live.when(
        loading: () => loading,
        error: (e, _) => AppCard(
          child: ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(liveProvider(gw))),
        ),
        data: (l) {
          final g = p.data;
          final ev = b.eventById(gw);
          final score = LivePointsCalculator(b, l.data, fixtures).score(g, estimateAutoSubs: ev?.finished != true);
          final rows = {for (final r in score.rows) r.pick.element: r};
          final h = g.history;
          final official = h?.points;
          final points = official ?? score.total;
          final bench = h?.pointsOnBench ?? score.benchPoints;
          final hit = h?.transfersCost ?? 0;

          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AppCard(
              key: const Key('gw_points_summary'),
              child: Column(children: [
                IntrinsicHeight(
                  child: Row(children: [
                    Expanded(
                      child: StatTile(
                        label: 'Points',
                        value: '$points',
                        caption: hit > 0 ? '-$hit hit · net ${points - hit}' : (official == null ? 'provisional' : null),
                      ),
                    ),
                    const VerticalDivider(width: Gap.l),
                    Expanded(child: StatTile(label: 'Average', value: ev == null || ev.averageScore == 0 ? '—' : '${ev.averageScore}')),
                    const VerticalDivider(width: Gap.l),
                    Expanded(child: StatTile(label: 'Highest', value: ev == null || ev.highestScore == 0 ? '—' : '${ev.highestScore}')),
                  ]),
                ),
                const Divider(height: Gap.xl),
                IntrinsicHeight(
                  child: Row(children: [
                    Expanded(child: StatTile(label: 'GW rank', value: Fmt.rank(h?.rank))),
                    const VerticalDivider(width: Gap.l),
                    Expanded(child: StatTile(label: 'Transfers', value: '${h?.transfers ?? 0}', caption: hit > 0 ? '-$hit pts' : null)),
                    const VerticalDivider(width: Gap.l),
                    Expanded(child: StatTile(label: 'Bench pts', value: '$bench')),
                  ]),
                ),
                if (g.activeChip != null || h?.overallRank != null) ...[
                  const SizedBox(height: Gap.m),
                  Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                    if (g.activeChip != null) Pill('${Fmt.chipName(g.activeChip)} played', icon: Icons.bolt_rounded, dense: true),
                    if (h?.overallRank != null) Pill('Overall rank ${Fmt.rank(h!.overallRank)}', dense: true),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: Gap.m),
            PitchView(
              key: const Key('gw_points_pitch'),
              bootstrap: b,
              picks: g.picks,
              label: (pick, player) {
                final r = rows[pick.element];
                final pts = r == null ? 0 : (r.effectiveMultiplier == 0 ? r.points : r.contribution);
                return (top: '', bottom: '$pts pts', bottomColor: null);
              },
              badges: (pick) {
                final r = rows[pick.element];
                if (r == null || !(r.autoSubbedIn || r.autoSubbedOut)) return null;
                return Icon(
                  r.autoSubbedIn ? Icons.arrow_circle_up_rounded : Icons.arrow_circle_down_rounded,
                  size: 16,
                  color: r.autoSubbedIn ? c.success : c.danger,
                );
              },
              onTap: (pick) {
                final r = rows[pick.element];
                showPlayerGwSheet(
                  context,
                  bootstrap: b,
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
            ),
            if (g.autoSubs.isNotEmpty || score.autoSubsEstimated) ...[
              const SectionHeader('Automatic substitutions'),
              AppCard(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final r in score.rows.where((r) => r.autoSubbedIn))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(Icons.arrow_circle_up_rounded, size: 16, color: c.success),
                        const SizedBox(width: 6),
                        Expanded(child: Text(r.player?.webName ?? '—')),
                      ]),
                    ),
                  for (final r in score.rows.where((r) => r.autoSubbedOut))
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(Icons.arrow_circle_down_rounded, size: 16, color: c.danger),
                        const SizedBox(width: 6),
                        Expanded(child: Text(r.player?.webName ?? '—')),
                      ]),
                    ),
                  if (score.autoSubsEstimated)
                    Padding(
                      padding: const EdgeInsets.only(top: Gap.s),
                      child: Text('Estimated by this app until FPL processes substitutions.',
                          style: TextStyle(fontSize: 12, color: c.muted)),
                    ),
                ]),
              ),
            ],
            const SizedBox(height: Gap.m),
            Text('Tap a player to see their points breakdown for this gameweek.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted)),
          ]);
        },
      ),
    );
  }
}
