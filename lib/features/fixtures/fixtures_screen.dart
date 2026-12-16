import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_widgets.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/fixture_difficulty.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';
import '../table/league_table_screen.dart';

class FixturesScreen extends ConsumerWidget {
  const FixturesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final fixtures = ref.watch(fixturesProvider);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Fixtures'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Gameweeks'),
              Tab(key: Key('tab_table'), text: 'Table'),
              Tab(text: 'Difficulty'),
              Tab(text: 'Clubs'),
            ],
          ),
        ),
        bottomNavigationBar: const AdaptiveBanner(),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (b) => AsyncView(
            value: fixtures,
            onRetry: () => ref.invalidate(fixturesProvider),
            data: (f) => TabBarView(children: [
              _GameweekTab(bootstrap: b.data, fixtures: f.data, fetchedAt: f.fetchedAt, offline: f.offline),
              LeagueTableView(
                  bootstrap: b.data, fixtures: f.data, fetchedAt: f.fetchedAt, offline: f.offline),
              _MatrixTab(bootstrap: b.data, fixtures: f.data),
              _ClubTab(bootstrap: b.data, fixtures: f.data),
            ]),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- gameweeks

class _GameweekTab extends ConsumerStatefulWidget {
  const _GameweekTab({
    required this.bootstrap,
    required this.fixtures,
    required this.fetchedAt,
    required this.offline,
  });
  final Bootstrap bootstrap;
  final List<Fixture> fixtures;
  final DateTime fetchedAt;
  final bool offline;

  @override
  ConsumerState<_GameweekTab> createState() => _GameweekTabState();
}

class _GameweekTabState extends ConsumerState<_GameweekTab> with AutomaticKeepAliveClientMixin {
  late int _gw = widget.bootstrap.isGameweekLive
      ? widget.bootstrap.currentGw!
      : (widget.bootstrap.nextGw ?? widget.bootstrap.currentGw ?? 1);

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = widget.bootstrap;
    final c = AppColors.of(context);
    final ev = b.eventById(_gw);
    final list = widget.fixtures.where((f) => f.event == _gw).toList()
      ..sort((a, x) => (a.kickoff ?? DateTime(2100)).compareTo(x.kickoff ?? DateTime(2100)));
    final groups = <String, List<Fixture>>{};
    for (final f in list) {
      final key = f.kickoff == null ? 'Date to be confirmed' : Fmt.dayHeader(f.kickoff!);
      groups.putIfAbsent(key, () => []).add(f);
    }
    final unscheduled = widget.fixtures.where((f) => f.event == null).length;

    return RefreshIndicator(
      onRefresh: () => Refresh.core(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
        children: [
          if (widget.offline) OfflineBanner(fetchedAt: widget.fetchedAt),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: Gap.s, vertical: Gap.s),
            child: Row(children: [
              IconButton(
                onPressed: _gw > 1 ? () => setState(() => _gw--) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Column(children: [
                  Text(ev?.name ?? 'Gameweek $_gw',
                      style: Theme.of(context).textTheme.titleMedium),
                  Text(
                    ev == null
                        ? ''
                        : ev.isCurrent && !ev.finished
                            ? 'In progress · deadline ${Fmt.dateTime(ev.deadline)}'
                            : ev.finished
                                ? 'Finished · average ${ev.averageScore}'
                                : 'Deadline ${Fmt.dateTime(ev.deadline)}',
                    style: TextStyle(fontSize: 12, color: c.muted),
                  ),
                ]),
              ),
              IconButton(
                onPressed: _gw < b.events.length ? () => setState(() => _gw++) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ]),
          ),
          if (list.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Gap.xl),
              child: EmptyView(icon: Icons.event_busy_rounded, title: 'No fixtures in this gameweek'),
            ),
          for (final g in groups.entries) ...[
            SectionHeader(g.key),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < g.value.length; i++) ...[
                  if (i > 0) const Divider(indent: Gap.l, endIndent: Gap.l),
                  FixtureRow(bootstrap: b, fixture: g.value[i]),
                ],
              ]),
            ),
          ],
          if (unscheduled > 0)
            Padding(
              padding: const EdgeInsets.only(top: Gap.l),
              child: Text('$unscheduled postponed fixture(s) are awaiting a new date.',
                  textAlign: TextAlign.center, style: TextStyle(color: c.muted, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

class FixtureRow extends StatelessWidget {
  const FixtureRow({super.key, required this.bootstrap, required this.fixture});
  final Bootstrap bootstrap;
  final Fixture fixture;

  @override
  Widget build(BuildContext context) {
    final f = fixture;
    final c = AppColors.of(context);
    final b = bootstrap;
    final status = f.status;
    final center = switch (status) {
      FixtureStatus.scheduled || FixtureStatus.unscheduled => Text(
          f.kickoff == null ? 'TBC' : Fmt.time(f.kickoff),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
      _ => Text('${f.teamHScore ?? 0} – ${f.teamAScore ?? 0}',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17)),
    };
    final statusLabel = switch (status) {
      FixtureStatus.live => Pill("LIVE ${f.minutes}'", color: c.danger.withValues(alpha: 0.15), textColor: c.danger, dense: true),
      FixtureStatus.provisional => Pill('FT · provisional', color: c.warning.withValues(alpha: 0.15), textColor: c.warning, dense: true),
      FixtureStatus.finished => Text('FT', style: TextStyle(fontSize: 11, color: c.muted, fontWeight: FontWeight.w700)),
      _ => const SizedBox.shrink(),
    };
    return InkWell(
      onTap: f.started ? () => showFixtureDetails(context, b, f) : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.m),
        child: Row(children: [
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Flexible(
                child: Text(b.team(f.teamH)?.name ?? '—',
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
              const SizedBox(width: 8),
              TeamBadge(b.teamShort(f.teamH), size: 28),
            ]),
          ),
          SizedBox(
            width: 86,
            child: Column(children: [
              center,
              const SizedBox(height: 3),
              if (status == FixtureStatus.scheduled)
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  FdrChip(label: '${f.teamHDifficulty}', difficulty: f.teamHDifficulty, width: 22, dense: true),
                  const SizedBox(width: 4),
                  FdrChip(label: '${f.teamADifficulty}', difficulty: f.teamADifficulty, width: 22, dense: true),
                ])
              else
                statusLabel,
            ]),
          ),
          Expanded(
            child: Row(children: [
              TeamBadge(b.teamShort(f.teamA), size: 28),
              const SizedBox(width: 8),
              Flexible(
                child: Text(b.team(f.teamA)?.name ?? '—',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Goals, assists, cards and bonus for a played fixture.
void showFixtureDetails(BuildContext context, Bootstrap b, Fixture f) {
  showModalBottomSheet<void>(
    context: context, useRootNavigator: true,
    isScrollControlled: true,
    builder: (ctx) {
      final c = AppColors.of(ctx);
      Widget stat(String id, String label) {
        final s = f.stat(id);
        if (s == null || (s.home.isEmpty && s.away.isEmpty)) return const SizedBox.shrink();
        String names(List<({int element, int value})> l) => l
            .map((e) => '${b.player(e.element)?.webName ?? '#${e.element}'}${e.value > 1 ? ' ×${e.value}' : ''}')
            .join('\n');
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.s),
          child: Column(children: [
            Text(label.toUpperCase(),
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted, letterSpacing: 0.8)),
            const SizedBox(height: 4),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(child: Text(names(s.home), textAlign: TextAlign.right)),
              const SizedBox(width: Gap.xl),
              Expanded(child: Text(names(s.away))),
            ]),
          ]),
        );
      }

      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.92,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
          children: [
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TeamBadge(b.teamShort(f.teamH), size: 40),
              const SizedBox(width: Gap.l),
              Text('${f.teamHScore ?? 0} – ${f.teamAScore ?? 0}',
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(width: Gap.l),
              TeamBadge(b.teamShort(f.teamA), size: 40),
            ]),
            const SizedBox(height: Gap.s),
            Text(
              f.finished
                  ? 'Full time · bonus confirmed'
                  : f.finishedProvisional
                      ? 'Full time · bonus provisional'
                      : "Live · ${f.minutes}' · all stats provisional",
              textAlign: TextAlign.center,
              style: TextStyle(color: c.muted),
            ),
            const Divider(height: Gap.xl),
            stat('goals_scored', 'Goals'),
            stat('assists', 'Assists'),
            stat('own_goals', 'Own goals'),
            stat('penalties_saved', 'Penalties saved'),
            stat('penalties_missed', 'Penalties missed'),
            stat('yellow_cards', 'Yellow cards'),
            stat('red_cards', 'Red cards'),
            stat('saves', 'Saves'),
            stat('bonus', 'Bonus'),
          ],
        ),
      );
    },
  );
}

// --------------------------------------------------------------- matrix

class _MatrixTab extends StatefulWidget {
  const _MatrixTab({required this.bootstrap, required this.fixtures});
  final Bootstrap bootstrap;
  final List<Fixture> fixtures;

  @override
  State<_MatrixTab> createState() => _MatrixTabState();
}

class _MatrixTabState extends State<_MatrixTab> with AutomaticKeepAliveClientMixin {
  int _span = 6;
  bool _sortByEase = true;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = widget.bootstrap;
    final c = AppColors.of(context);
    final fd = FixtureDifficulty(b, widget.fixtures);
    final start = b.nextGw ?? (b.currentGw ?? 1);
    final end = (start + _span - 1).clamp(start, 38);
    final teams = _sortByEase
        ? fd.teamsByEase(start, _span)
        : ([...b.teams]..sort((a, x) => a.name.compareTo(x.name)));
    const cellW = 54.0;
    const nameW = 58.0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final n in [3, 6, 8])
            ChoiceChip(
              label: Text('$n GWs'),
              selected: _span == n,
              onSelected: (_) => setState(() => _span = n),
            ),
          FilterChip(
            label: const Text('Easiest first'),
            selected: _sortByEase,
            onSelected: (v) => setState(() => _sortByEase = v),
          ),
        ]),
        const SizedBox(height: Gap.m),
        AppCard(
          padding: const EdgeInsets.all(Gap.s),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                const SizedBox(width: nameW),
                for (var gw = start; gw <= end; gw++)
                  SizedBox(
                    width: cellW,
                    child: Text('GW$gw',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted)),
                  ),
                SizedBox(
                  width: 46,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('AVG', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted)),
                  ]),
                ),
              ]),
              const SizedBox(height: 4),
              for (final team in teams)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    SizedBox(
                      width: nameW,
                      child: Row(children: [
                        TeamBadge(team.shortName, size: 22),
                        const SizedBox(width: 4),
                        Text(team.shortName, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 11.5)),
                      ]),
                    ),
                    for (final entry in fd.forTeam(team.id, start, _span).entries)
                      SizedBox(
                        width: cellW,
                        height: 34,
                        child: Padding(
                          padding: const EdgeInsets.all(1.5),
                          child: entry.value.isEmpty
                              ? Container(
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    border: Border.all(color: c.cardBorder),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text('BLANK',
                                      style: TextStyle(fontSize: 9, color: c.muted, fontWeight: FontWeight.w800)),
                                )
                              : Column(children: [
                                  for (final cell in entry.value)
                                    Expanded(
                                      child: Padding(
                                        padding: const EdgeInsets.only(bottom: 1),
                                        child: FdrChip(
                                          label: cell.isHome
                                              ? b.teamShort(cell.opponent)
                                              : b.teamShort(cell.opponent).toLowerCase(),
                                          difficulty: cell.difficulty,
                                          dense: true,
                                        ),
                                      ),
                                    ),
                                ]),
                        ),
                      ),
                    SizedBox(
                      width: 46,
                      child: Text(fd.averageDifficulty(team.id, start, _span).toStringAsFixed(2),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12)),
                    ),
                  ]),
                ),
            ]),
          ),
        ),
        const SizedBox(height: Gap.s),
        Text('Upper case = home, lower case = away. Colours are the official FPL fixture difficulty ratings (1 easiest – 5 hardest).',
            style: TextStyle(color: c.muted, fontSize: 11.5)),
        const DataSourceNote(
            text: 'AVG and "Easiest first" ordering are calculated by Nexus XI (blank gameweeks count as 5, double gameweeks lower the score).'),
        const SizedBox(height: Gap.s),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (var d = 1; d <= 5; d++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: FdrChip(label: '$d', difficulty: d, width: 32),
            ),
        ]),
      ],
    );
  }
}

// ----------------------------------------------------------------- clubs

class _ClubTab extends StatefulWidget {
  const _ClubTab({required this.bootstrap, required this.fixtures});
  final Bootstrap bootstrap;
  final List<Fixture> fixtures;

  @override
  State<_ClubTab> createState() => _ClubTabState();
}

class _ClubTabState extends State<_ClubTab> with AutomaticKeepAliveClientMixin {
  int? _team;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = widget.bootstrap;
    final c = AppColors.of(context);
    final teams = [...b.teams]..sort((a, x) => a.name.compareTo(x.name));
    final teamId = _team ?? teams.first.id;
    final table = computeTeamTable(b, widget.fixtures);
    final row = table.where((r) => r.team.id == teamId).firstOrNull;
    final pos = row == null ? null : table.indexOf(row) + 1;
    final upcoming = widget.fixtures.where((f) => f.involves(teamId) && !f.started).toList()
      ..sort((a, x) => (a.kickoff ?? DateTime(2100)).compareTo(x.kickoff ?? DateTime(2100)));
    final results = widget.fixtures.where((f) => f.involves(teamId) && f.started).toList()
      ..sort((a, x) => (x.kickoff ?? DateTime(2000)).compareTo(a.kickoff ?? DateTime(2000)));

    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              for (final t in teams)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    avatar: TeamBadge(t.shortName, size: 20),
                    label: Text(t.shortName),
                    selected: t.id == teamId,
                    onSelected: (_) => setState(() => _team = t.id),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: Gap.m),
        if (row != null)
          AppCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                TeamBadge(row.team.shortName, size: 40),
                const SizedBox(width: Gap.m),
                Expanded(child: Text(row.team.name, style: Theme.of(context).textTheme.titleLarge)),
                const CalcMark(),
              ]),
              const SizedBox(height: Gap.m),
              Row(children: [
                Expanded(child: StatTile(label: 'Position', value: '$pos', calculated: true)),
                Expanded(child: StatTile(label: 'Points', value: '${row.points}', calculated: true)),
                Expanded(child: StatTile(label: 'W-D-L', value: '${row.won}-${row.drawn}-${row.lost}', calculated: true)),
                Expanded(child: StatTile(label: 'GD', value: Fmt.signed(row.gd), calculated: true)),
              ]),
              const SizedBox(height: Gap.m),
              Row(children: [
                Text('Form ', style: TextStyle(color: c.muted, fontSize: 12)),
                for (final r in row.form.reversed.take(6).toList().reversed)
                  Container(
                    margin: const EdgeInsets.only(right: 3),
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: r == 'W' ? c.success : r == 'D' ? c.muted : c.danger,
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: Text(r, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 11)),
                  ),
              ]),
            ]),
          ),
        SectionHeader('Upcoming (${upcoming.length})'),
        if (upcoming.isEmpty)
          const AppCard(child: Text('No remaining fixtures.'))
        else
          AppCard(
            padding: const EdgeInsets.symmetric(vertical: Gap.xs),
            child: Column(children: [
              for (final f in upcoming.take(10))
                ListTile(
                  dense: true,
                  leading: TeamBadge(b.teamShort(f.opponentOf(teamId)), size: 30),
                  title: Text('${b.team(f.opponentOf(teamId))?.name} (${f.isHome(teamId) ? 'H' : 'A'})',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('${f.event == null ? 'TBC' : 'GW${f.event}'} · ${Fmt.kickoff(f.kickoff)}'),
                  trailing: FdrChip(label: '${f.difficultyFor(teamId)}', difficulty: f.difficultyFor(teamId), width: 30),
                ),
            ]),
          ),
        SectionHeader('Results (${results.length})'),
        if (results.isEmpty)
          const AppCard(child: Text('No matches played yet.'))
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final f in results.take(10)) FixtureRow(bootstrap: b, fixture: f),
            ]),
          ),
        const SizedBox(height: Gap.m),
        OutlinedButton.icon(
          onPressed: () => context.push('/stats'),
          icon: const Icon(Icons.leaderboard_rounded),
          label: const Text('Team statistics'),
        ),
      ],
    );
  }
}
