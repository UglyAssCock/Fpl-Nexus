import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/fixture_difficulty.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/official_images.dart';
import '../../ui/widgets/shirt.dart';
import '../../ui/widgets/states.dart';
import '../../ui/widgets/team_style.dart';

/// Stand-alone Premier League table (from More / Home).
class LeagueTableScreen extends ConsumerWidget {
  const LeagueTableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final fixtures = ref.watch(fixturesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Premier League table')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) => AsyncView(
          value: fixtures,
          onRetry: () => ref.invalidate(fixturesProvider),
          data: (f) => RefreshIndicator(
            onRefresh: () => Refresh.core(ref),
            child: LeagueTableView(
              bootstrap: b.data,
              fixtures: f.data,
              fetchedAt: f.fetchedAt,
              offline: f.offline,
            ),
          ),
        ),
      ),
    );
  }
}

/// Interactive league table: overall / home / away, qualification zones,
/// recent form, and a tap-to-expand panel per club with its latest results,
/// next fixtures and top FPL performers.
class LeagueTableView extends StatefulWidget {
  const LeagueTableView({
    super.key,
    required this.bootstrap,
    required this.fixtures,
    this.fetchedAt,
    this.offline = false,
  });

  final Bootstrap bootstrap;
  final List<Fixture> fixtures;
  final DateTime? fetchedAt;
  final bool offline;

  @override
  State<LeagueTableView> createState() => _LeagueTableViewState();
}

class _LeagueTableViewState extends State<LeagueTableView>
    with AutomaticKeepAliveClientMixin {
  TableVenue _venue = TableVenue.all;
  int? _expanded;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = AppColors.of(context);
    final table = computeTeamTable(
      widget.bootstrap,
      widget.fixtures,
      venue: _venue,
    );
    final live = widget.fixtures
        .where((f) => f.isLive)
        .expand((f) => [f.teamH, f.teamA])
        .toSet();
    final wide = MediaQuery.sizeOf(context).width >= 360;

    return ListView(
      key: const Key('league_table'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        Row(
          children: [
            Expanded(
              child: SegmentedButton<TableVenue>(
                key: const Key('table_venue'),
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: TableVenue.all, label: Text('Overall')),
                  ButtonSegment(value: TableVenue.home, label: Text('Home')),
                  ButtonSegment(value: TableVenue.away, label: Text('Away')),
                ],
                selected: {_venue},
                onSelectionChanged: (s) => setState(() {
                  _venue = s.first;
                  _expanded = null;
                }),
              ),
            ),
          ],
        ),
        if (widget.fetchedAt != null) ...[
          const SizedBox(height: Gap.s),
          Align(
            alignment: Alignment.centerLeft,
            child: FreshnessBadge(
              fetchedAt: widget.fetchedAt!,
              offline: widget.offline,
            ),
          ),
        ],
        const SizedBox(height: Gap.s),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              _HeaderRow(wide: wide),
              const Divider(height: 1),
              for (var i = 0; i < table.length; i++) ...[
                _TeamRow(
                  key: Key('table_row_${table[i].team.shortName}'),
                  position: i + 1,
                  total: table.length,
                  row: table[i],
                  wide: wide,
                  live: live.contains(table[i].team.id),
                  expanded: _expanded == table[i].team.id,
                  onTap: () => setState(
                    () => _expanded = _expanded == table[i].team.id
                        ? null
                        : table[i].team.id,
                  ),
                ),
                if (_expanded == table[i].team.id)
                  _TeamPanel(
                    bootstrap: widget.bootstrap,
                    fixtures: widget.fixtures,
                    row: table[i],
                  ),
                if (i < table.length - 1)
                  Divider(height: 1, color: c.cardBorder),
              ],
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        Wrap(
          spacing: Gap.l,
          runSpacing: Gap.s,
          children: [
            _Legend(
              color: _zoneColor(context, 1, 20)!,
              text: 'Champions League places',
            ),
            _Legend(color: _zoneColor(context, 20, 20)!, text: 'Relegation'),
            if (live.isNotEmpty)
              _Legend(color: c.danger, text: 'Playing now', dot: true),
          ],
        ),
        const SizedBox(height: Gap.s),
        const DataSourceNote(
          text:
              'Calculated by this app from official FPL match results (sorted by points, '
              'goal difference, then goals scored). Points deductions and head-to-head '
              'tie-breaks are not applied, so it can differ from the official table.',
        ),
      ],
    );
  }
}

Color? _zoneColor(BuildContext context, int pos, int total) {
  if (pos <= 4) return const Color(0xFF2F6FED);
  if (pos > total - 3) return AppColors.of(context).danger;
  return null;
}

const _numW = 26.0;

class _HeaderRow extends StatelessWidget {
  const _HeaderRow({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      color: AppColors.of(context).muted,
    );
    Widget n(String t) => SizedBox(
      width: _numW,
      child: Text(t, style: style, textAlign: TextAlign.center),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.s),
      child: Row(
        children: [
          SizedBox(width: 28, child: Text('#', style: style)),
          Expanded(child: Text('Club', style: style)),
          n('P'),
          if (wide) ...[n('W'), n('D'), n('L')],
          SizedBox(
            width: 34,
            child: Text('GD', style: style, textAlign: TextAlign.center),
          ),
          SizedBox(
            width: 34,
            child: Text('Pts', style: style, textAlign: TextAlign.center),
          ),
          if (wide) const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    super.key,
    required this.position,
    required this.total,
    required this.row,
    required this.wide,
    required this.live,
    required this.expanded,
    required this.onTap,
  });

  final int position;
  final int total;
  final TeamFormRow row;
  final bool wide;
  final bool live;
  final bool expanded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final zone = _zoneColor(context, position, total);
    Widget n(String t) => SizedBox(
      width: _numW,
      child: Text(
        t,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13),
      ),
    );
    return Material(
      color: expanded
          ? scheme.primary.withValues(alpha: 0.08)
          : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(color: zone ?? Colors.transparent, width: 3),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(Gap.m - 3, 10, Gap.m, 10),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '$position',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: zone ?? c.muted,
                  ),
                ),
              ),
              TeamBadge(row.team.shortName, size: 24),
              const SizedBox(width: Gap.s),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        wide ? row.team.name : row.team.shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (live) ...[
                      const SizedBox(width: 4),
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: c.danger,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              n('${row.played}'),
              if (wide) ...[
                n('${row.won}'),
                n('${row.drawn}'),
                n('${row.lost}'),
              ],
              SizedBox(
                width: 34,
                child: Text(
                  Fmt.signed(row.gd),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: c.muted),
                ),
              ),
              SizedBox(
                width: 34,
                child: Text(
                  '${row.points}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              if (wide)
                Icon(
                  expanded
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: c.muted,
                )
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Details for one club, shown when its row is tapped.
class _TeamPanel extends ConsumerWidget {
  const _TeamPanel({
    required this.bootstrap,
    required this.fixtures,
    required this.row,
  });
  final Bootstrap bootstrap;
  final List<Fixture> fixtures;
  final TeamFormRow row;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final t = row.team;
    final recent = row.matches.reversed.take(5).toList();
    final next = FixtureDifficulty(
      bootstrap,
      fixtures,
    ).upcomingForTeam(t.id, limit: 5);
    final top =
        bootstrap.players.where((p) => p.teamId == t.id && !p.removed).toList()
          ..sort((a, b) => b.totalPoints.compareTo(a.totalPoints));
    final label = TextStyle(
      fontSize: 11.5,
      fontWeight: FontWeight.w700,
      color: c.muted,
    );

    return Container(
      key: Key('table_panel_${t.shortName}'),
      color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.04),
      padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.m, Gap.m),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    Pill('GF ${row.gf}', dense: true),
                    Pill('GA ${row.ga}', dense: true),
                    Pill('CS ${row.cleanSheets}', dense: true),
                    Pill(
                      'W ${row.won} · D ${row.drawn} · L ${row.lost}',
                      dense: true,
                    ),
                  ],
                ),
              ),
              Shirt(teamShort: t.shortName, size: 36),
            ],
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: Gap.m),
            Text('Latest results', style: label),
            const SizedBox(height: 6),
            for (final f in recent)
              _ResultLine(bootstrap: bootstrap, fixture: f, teamId: t.id),
          ],
          if (next.isNotEmpty) ...[
            const SizedBox(height: Gap.m),
            Text('Next fixtures', style: label),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in next)
                  IntrinsicWidth(
                    child: FdrChip(
                      label:
                          '${f.fixture.event == null ? '' : 'GW${f.fixture.event} '}'
                          '${bootstrap.teamShort(f.opponent)} ${f.isHome ? '(H)' : '(A)'}',
                      difficulty: f.difficulty,
                    ),
                  ),
              ],
            ),
          ],
          if (top.isNotEmpty) ...[
            const SizedBox(height: Gap.m),
            Text('Top FPL scorers', style: label),
            const SizedBox(height: 6),
            SizedBox(
              height: 96,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: top.length.clamp(0, 6),
                separatorBuilder: (_, _) => const SizedBox(width: Gap.s),
                itemBuilder: (context, i) {
                  final p = top[i];
                  return InkWell(
                    borderRadius: BorderRadius.circular(Gap.radiusS),
                    onTap: () => context.push('/player/${p.id}'),
                    child: SizedBox(
                      width: 70,
                      child: Column(
                        children: [
                          PlayerPhoto(
                            playerCode: p.code,
                            tint: TeamStyle.of(t.shortName).primary,
                            size: 52,
                            fallback: Shirt(
                              teamShort: t.shortName,
                              goalkeeper: p.positionId == 1,
                              size: 40,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p.webName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${p.totalPoints} pts',
                            style: TextStyle(fontSize: 11, color: c.muted),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ResultLine extends StatelessWidget {
  const _ResultLine({
    required this.bootstrap,
    required this.fixture,
    required this.teamId,
  });
  final Bootstrap bootstrap;
  final Fixture fixture;
  final int teamId;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final home = fixture.isHome(teamId);
    final us = home ? fixture.teamHScore ?? 0 : fixture.teamAScore ?? 0;
    final them = home ? fixture.teamAScore ?? 0 : fixture.teamHScore ?? 0;
    final (letter, color) = us > them
        ? ('W', c.success)
        : us < them
        ? ('L', c.danger)
        : ('D', c.muted);
    final opp = fixture.opponentOf(teamId);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              letter,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w900,
                color: AppTheme.onColor(color),
              ),
            ),
          ),
          const SizedBox(width: Gap.s),
          TeamBadge(bootstrap.teamShort(opp), size: 18),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              '${home ? 'vs' : 'at'} ${bootstrap.team(opp)?.name ?? '—'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Text(
            '$us–$them',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          const SizedBox(width: Gap.s),
          Text(
            fixture.event == null ? '' : 'GW${fixture.event}',
            style: TextStyle(fontSize: 11, color: c.muted),
          ),
        ],
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text, this.dot = false});
  final Color color;
  final String text;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: dot ? 8 : 4,
          height: dot ? 8 : 14,
          decoration: BoxDecoration(
            color: color,
            shape: dot ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: dot ? null : BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 6),
        Text(
          text,
          style: TextStyle(fontSize: 12, color: AppColors.of(context).muted),
        ),
      ],
    );
  }
}
