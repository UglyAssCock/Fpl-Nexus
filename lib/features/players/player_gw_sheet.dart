import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/live.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/official_images.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/team_style.dart';

/// How a player counted in a manager's team that gameweek (optional).
class PickContext {
  const PickContext({
    this.multiplier = 1,
    this.isCaptain = false,
    this.isViceCaptain = false,
    this.onBench = false,
    this.autoSubbedIn = false,
    this.autoSubbedOut = false,
  });

  /// Effective multiplier (0 = did not count, 2 = captain, 3 = triple captain).
  final int multiplier;
  final bool isCaptain;
  final bool isViceCaptain;
  final bool onBench;
  final bool autoSubbedIn;
  final bool autoSubbedOut;
}

/// A player's official points breakdown for one gameweek, with a button to
/// open the full player profile.
Future<void> showPlayerGwSheet(
  BuildContext context, {
  required Bootstrap bootstrap,
  required int playerId,
  required int gw,
  PickContext? pick,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => PlayerGwSheet(bootstrap: bootstrap, playerId: playerId, gw: gw, pick: pick),
  );
}

/// Readable label for a live "explain" identifier.
String explainLabel(String id) => switch (id) {
      'minutes' => 'Minutes played',
      'goals_scored' => 'Goals scored',
      'assists' => 'Assists',
      'clean_sheets' => 'Clean sheet',
      'goals_conceded' => 'Goals conceded',
      'own_goals' => 'Own goals',
      'penalties_saved' => 'Penalties saved',
      'penalties_missed' => 'Penalties missed',
      'yellow_cards' => 'Yellow card',
      'red_cards' => 'Red card',
      'saves' => 'Saves',
      'bonus' => 'Bonus',
      'defensive_contribution' => 'Defensive contribution',
      _ => id.isEmpty ? '—' : (id[0].toUpperCase() + id.substring(1)).replaceAll('_', ' '),
    };

class PlayerGwSheet extends ConsumerWidget {
  const PlayerGwSheet({
    super.key,
    required this.bootstrap,
    required this.playerId,
    required this.gw,
    this.pick,
  });

  final Bootstrap bootstrap;
  final int playerId;
  final int gw;
  final PickContext? pick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = bootstrap;
    final c = AppColors.of(context);
    final t = Theme.of(context).textTheme;
    final p = b.player(playerId);
    final team = p == null ? null : b.team(p.teamId);
    final live = ref.watch(liveProvider(gw));
    final allFixtures = ref.watch(fixturesProvider).value?.data ?? const <Fixture>[];
    final fixtures = p == null
        ? const <Fixture>[]
        : (allFixtures.where((f) => f.event == gw && f.involves(p.teamId)).toList()
          ..sort((x, y) => (x.kickoff ?? DateTime(2100)).compareTo(y.kickoff ?? DateTime(2100))));

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: SingleChildScrollView(
          key: const Key('player_gw_sheet'),
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.l),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              PlayerPhoto(
                playerCode: p?.code ?? 0,
                tint: TeamStyle.of(team?.shortName ?? '').primary,
                size: 56,
                fallback: Shirt(teamShort: team?.shortName ?? '', goalkeeper: p?.positionId == 1, size: 44),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p?.webName ?? 'Player', style: t.titleLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    '${team?.name ?? '—'} · ${p == null ? '—' : b.positionShort(p.positionId)} · ${b.eventById(gw)?.name ?? 'GW$gw'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.muted, fontSize: 12.5),
                  ),
                ]),
              ),
            ]),
            const SizedBox(height: Gap.m),
            live.when(
              loading: () => const Shimmering(child: SkeletonBox(height: 180, radius: Gap.radius)),
              error: (e, _) => ErrorView(error: e, compact: true, onRetry: () => ref.invalidate(liveProvider(gw))),
              data: (l) => _Breakdown(
                bootstrap: b,
                player: p,
                live: l.data[playerId],
                fixtures: fixtures,
                pick: pick,
              ),
            ),
            const SizedBox(height: Gap.l),
            FilledButton.icon(
              key: const Key('player_gw_profile'),
              onPressed: () {
                final router = GoRouter.of(context);
                Navigator.of(context).pop();
                router.push('/player/$playerId');
              },
              icon: const Icon(Icons.person_rounded),
              label: const Text('Player profile'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({
    required this.bootstrap,
    required this.player,
    required this.live,
    required this.fixtures,
    required this.pick,
  });

  final Bootstrap bootstrap;
  final Player? player;
  final LiveElement? live;
  final List<Fixture> fixtures;
  final PickContext? pick;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = Theme.of(context).textTheme;
    final b = bootstrap;
    final l = live;
    final raw = l?.totalPoints ?? 0;
    final pk = pick;
    final mult = pk?.multiplier ?? 1;
    final counted = pk == null ? raw : (mult == 0 ? raw : raw * mult);

    final tags = <Widget>[
      if (pk?.isCaptain == true) Pill(mult >= 3 ? 'Triple captain ×3' : 'Captain ×2', dense: true, icon: Icons.copyright_rounded),
      if (pk?.isViceCaptain == true && mult >= 2) const Pill('Vice took the armband', dense: true),
      if (pk?.isViceCaptain == true && mult < 2) const Pill('Vice-captain', dense: true),
      if (pk?.autoSubbedIn == true) Pill('Auto-sub in', dense: true, textColor: c.success, color: c.success.withValues(alpha: 0.14)),
      if (pk?.autoSubbedOut == true) Pill('Auto-subbed out', dense: true, textColor: c.danger, color: c.danger.withValues(alpha: 0.14)),
      if (pk != null && pk.onBench && !pk.autoSubbedIn && mult == 0) const Pill('On the bench · not counted', dense: true),
      if (l?.inDreamteam == true) const Pill('Team of the week', dense: true, icon: Icons.star_rounded),
    ];

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('$counted',
                key: const Key('player_gw_points'),
                style: t.displaySmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(width: 6),
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  pk != null && mult > 1 ? 'points ($raw × $mult)' : 'points',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.muted),
                ),
              ),
            ),
          ]),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: Gap.s),
            Wrap(spacing: 6, runSpacing: 6, children: tags),
          ],
          if (l != null) ...[
            const Divider(height: Gap.xl),
            Row(children: [
              Expanded(child: StatTile(label: 'Minutes', value: '${l.minutes}')),
              Expanded(child: StatTile(label: 'BPS', value: '${l.bps}')),
              Expanded(child: StatTile(label: 'xG', value: l.expectedGoals.toStringAsFixed(2))),
              Expanded(child: StatTile(label: 'xA', value: l.expectedAssists.toStringAsFixed(2))),
            ]),
          ],
        ]),
      ),
      if (fixtures.isEmpty)
        Padding(
          padding: const EdgeInsets.only(top: Gap.m),
          child: AppCard(
            child: Text('No fixture this gameweek (blank).', style: TextStyle(color: c.muted)),
          ),
        ),
      for (final f in fixtures) ...[
        const SizedBox(height: Gap.m),
        _FixtureBreakdown(bootstrap: b, player: player, fixture: f, live: l),
      ],
    ]);
  }
}

class _FixtureBreakdown extends StatelessWidget {
  const _FixtureBreakdown({required this.bootstrap, required this.player, required this.fixture, required this.live});
  final Bootstrap bootstrap;
  final Player? player;
  final Fixture fixture;
  final LiveElement? live;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final b = bootstrap;
    final f = fixture;
    final teamId = player?.teamId ?? f.teamH;
    final home = f.isHome(teamId);
    final opp = home ? f.teamA : f.teamH;
    final rows = (live?.explain ?? const <LiveExplain>[]).where((e) => e.fixture == f.id).toList();
    final total = rows.fold<int>(0, (a, e) => a + e.points);
    final score = f.teamHScore == null || f.teamAScore == null
        ? null
        : '${b.teamShort(f.teamH)} ${f.teamHScore}–${f.teamAScore} ${b.teamShort(f.teamA)}';

    return AppCard(
      padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          TeamBadge(b.teamShort(opp), size: 22),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              'vs ${b.team(opp)?.name ?? b.teamShort(opp)} (${home ? 'H' : 'A'})',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          if (score != null) Pill(score, dense: true),
        ]),
        const SizedBox(height: Gap.s),
        if (!f.started && rows.isEmpty)
          Text('Kicks off ${Fmt.kickoff(f.kickoff)}', style: TextStyle(color: c.muted))
        else if (rows.isEmpty)
          Text('Did not play', style: TextStyle(color: c.muted))
        else ...[
          Row(children: [
            Expanded(child: Text('STAT', style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w700))),
            SizedBox(width: 56, child: Text('VALUE', textAlign: TextAlign.end, style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w700))),
            SizedBox(width: 56, child: Text('PTS', textAlign: TextAlign.end, style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 4),
          for (final e in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(child: Text(explainLabel(e.identifier))),
                SizedBox(width: 56, child: Text('${e.value}', textAlign: TextAlign.end)),
                SizedBox(
                  width: 56,
                  child: Text(
                    e.points > 0 ? '+${e.points}' : '${e.points}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: e.points < 0 ? c.danger : (e.points > 0 ? c.success : null),
                    ),
                  ),
                ),
              ]),
            ),
          const Divider(height: Gap.l),
          Row(children: [
            const Expanded(child: Text('Total', style: TextStyle(fontWeight: FontWeight.w800))),
            Text('$total pts', style: const TextStyle(fontWeight: FontWeight.w900)),
          ]),
        ],
      ]),
    );
  }
}
