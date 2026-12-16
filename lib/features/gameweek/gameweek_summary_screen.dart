import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
import '../../ui/widgets/pop.dart';
import '../../ui/widgets/states.dart';

/// Official gameweek summary: scores, most picked players, chips, transfers,
/// Team of the Week and Team of the Season.
class GameweekSummaryScreen extends ConsumerStatefulWidget {
  const GameweekSummaryScreen({super.key, this.initialGw});
  final int? initialGw;

  @override
  ConsumerState<GameweekSummaryScreen> createState() => _GameweekSummaryScreenState();
}

class _GameweekSummaryScreenState extends ConsumerState<GameweekSummaryScreen> {
  int? _gw;
  bool _season = false;

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(title: Text(_season ? 'Team of the Season' : 'Gameweek summary')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (bf) {
          final b = bf.data;
          final played = b.events.where((e) => e.finished || e.isCurrent).toList();
          if (played.isEmpty) {
            return const EmptyView(
                icon: Icons.calendar_today_rounded,
                title: 'Season not started',
                message: 'Gameweek summaries appear once the first gameweek is under way.');
          }
          final gw = _gw ?? widget.initialGw ?? b.currentGw ?? played.last.id;
          final ev = b.eventById(gw) ?? played.last;
          return ListView(
            key: const Key('gw_summary'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
            children: [
              SizedBox(
                height: 44,
                child: ListView(
                  key: const Key('gw_selector'),
                  scrollDirection: Axis.horizontal,
                  children: [
                    ChoiceChip(
                      key: const Key('gw_chip_season'),
                      avatar: const Icon(Icons.emoji_events_rounded, size: 16),
                      label: const Text('Season'),
                      selected: _season,
                      onSelected: (_) => setState(() => _season = true),
                    ),
                    for (final e in played.reversed)
                      Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: ChoiceChip(
                          key: Key('gw_chip_${e.id}'),
                          label: Text('GW${e.id}'),
                          selected: !_season && e.id == ev.id,
                          onSelected: (_) => setState(() {
                            _gw = e.id;
                            _season = false;
                          }),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Gap.s),
              if (_season) _DreamTeamSection(bootstrap: b, gw: null) else ...[
                _Overview(bootstrap: b, ev: ev),
                _DreamTeamSection(bootstrap: b, gw: ev.id),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.bootstrap, required this.ev});
  final Bootstrap bootstrap;
  final GameEvent ev;

  @override
  Widget build(BuildContext context) {
    final b = bootstrap;
    final c = AppColors.of(context);
    Widget player(String label, int? id, IconData icon, {String? extra}) {
      final p = id == null ? null : b.player(id);
      return ListTile(
        dense: true,
        leading: Icon(icon, size: 20),
        title: Text(label),
        subtitle: p == null ? null : Text(b.teamShort(p.teamId)),
        trailing: Text('${p?.webName ?? '—'}${extra == null ? '' : ' · $extra'}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        onTap: id == null ? null : () => context.push('/player/$id'),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(ev.name, subtitle: ev.finished ? 'Final, official' : 'In progress — provisional'),
      AppCard(
        key: const Key('gw_scores'),
        child: Row(children: [
          Expanded(
            child: InkWell(
              onTap: ev.highestScoringEntry == null ? null : () => context.push('/manager/${ev.highestScoringEntry}'),
              child: StatTile(label: 'Highest', value: '${ev.highestScore}',
                  caption: ev.highestScoringEntry == null ? 'points' : 'points · tap'),
            ),
          ),
          Expanded(child: StatTile(label: 'Average', value: '${ev.averageScore}', caption: 'points')),
          Expanded(child: StatTile(label: 'Transfers', value: Fmt.compact(ev.transfersMade), caption: 'made')),
        ]),
      ),
      const SizedBox(height: Gap.m),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(children: [
          player('Most selected', ev.mostSelected, Icons.groups_rounded),
          player('Most captained', ev.mostCaptained, Icons.copyright_rounded),
          player('Most vice-captained', ev.mostViceCaptained, Icons.verified_outlined),
          player('Most transferred in', ev.mostTransferredIn, Icons.login_rounded),
          player('Top scorer', ev.topElement, Icons.local_fire_department_rounded,
              extra: '${ev.topElementPoints} pts'),
        ]),
      ),
      const SectionHeader('Chips played'),
      AppCard(
        key: const Key('gw_chips'),
        child: Row(children: [
          for (final (chip, label) in const [
            ('wildcard', 'Wildcards'),
            ('bboost', 'Bench Boosts'),
            ('freehit', 'Free Hits'),
            ('3xc', 'Triple Captains'),
          ])
            Expanded(
              child: Column(children: [
                FittedBox(
                  child: Text(Fmt.compact(ev.chipCount(chip)),
                      style: const TextStyle(fontFamily: AppFonts.display, fontSize: 20)),
                ),
                const SizedBox(height: 2),
                Text(label.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: c.muted)),
              ]),
            ),
        ]),
      ),
    ]);
  }
}

class _DreamTeamSection extends ConsumerWidget {
  const _DreamTeamSection({required this.bootstrap, required this.gw});
  final Bootstrap bootstrap;
  final int? gw;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = bootstrap;
    final c = AppColors.of(context);
    final dt = ref.watch(dreamTeamProvider(gw));
    final title = gw == null ? 'Team of the Season' : 'GW$gw Team of the Week';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHeader(title, subtitle: 'Official FPL dream team'),
      AsyncView(
        value: dt,
        loading: const Shimmering(child: SkeletonBox(height: 420, radius: Gap.radius)),
        onRetry: () => ref.invalidate(dreamTeamProvider(gw)),
        data: (d) {
          final team = d.data;
          if (team.picks.isEmpty) {
            return AppCard(
                child: Text('Not published yet — FPL releases it once points are in.',
                    style: TextStyle(color: c.muted)));
          }
          final star = team.topPlayer == null ? null : b.player(team.topPlayer!);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: AppCard(
                  key: Key(gw == null ? 'tots_total' : 'totw_total'),
                  color: c.highlight,
                  child: StatTile(label: 'Total', value: Fmt.number(team.totalPoints), caption: 'points'),
                ),
              ),
              const SizedBox(width: Gap.m),
              Expanded(
                flex: 2,
                child: AppCard(
                  key: Key(gw == null ? 'player_of_season' : 'player_of_week'),
                  child: InkWell(
                    onTap: star == null ? null : () => context.push('/player/${star.id}'),
                    child: StatTile(
                      label: gw == null ? 'Player of the season' : 'Player of the week',
                      value: star?.webName ?? '—',
                      caption: star == null ? null : '${b.teamShort(star.teamId)} · ${team.topPoints} pts',
                    ),
                  ),
                ),
              ),
            ]),
            const SizedBox(height: Gap.m),
            SquadPitch(
              key: Key(gw == null ? 'tots_pitch' : 'totw_pitch'),
              rows: [
                for (final pos in [1, 2, 3, 4])
                  [
                    for (final p in team.picks)
                      if (b.player(p.element) case final pl? when pl.positionId == pos)
                        PitchSlot(
                          shirtTeam: b.teamShort(pl.teamId),
                          goalkeeper: pos == 1,
                          name: pl.webName,
                          top: '',
                          bottom: '${p.points} pts',
                          bottomColor: null,
                          captain: false,
                          vice: false,
                          selected: p.element == team.topPlayer,
                          highlighted: p.element == team.topPlayer,
                          dimmed: false,
                          flagged: false,
                          chance: null,
                          badge: p.element == team.topPlayer
                              ? Sticker(gw == null ? 'POTS' : 'POTW', size: 8)
                              : null,
                          onTap: () => context.push('/player/${pl.id}'),
                        ),
                  ],
              ],
            ),
            if (d.offline)
              Padding(
                padding: const EdgeInsets.only(top: Gap.s),
                child: OfflineBanner(fetchedAt: d.fetchedAt),
              ),
          ]);
        },
      ),
    ]);
  }
}

