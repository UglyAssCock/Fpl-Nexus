import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/live.dart';
import '../../domain/fixture_difficulty.dart';
import '../../state/data_providers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

/// Match centre for one fixture: facts, line-ups and statistics, all built
/// from official FPL data (fixtures, live gameweek and bootstrap).
class MatchScreen extends ConsumerWidget {
  const MatchScreen({super.key, required this.fixtureId});
  final int fixtureId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final fx = ref.watch(fixturesProvider);
    return AsyncView(
      value: boot,
      onRetry: () => ref.invalidate(bootstrapProvider),
      data: (b) => AsyncView(
        value: fx,
        onRetry: () => ref.invalidate(fixturesProvider),
        data: (all) {
          final f = all.data.where((x) => x.id == fixtureId).firstOrNull;
          if (f == null) {
            return Scaffold(
              appBar: AppBar(),
              body: const EmptyView(icon: Icons.sports_soccer_rounded, title: 'Match not found'),
            );
          }
          final live = f.started && f.event != null ? ref.watch(liveProvider(f.event!)).value?.data : null;
          return _MatchView(bootstrap: b.data, fixture: f, fixtures: all.data, live: live);
        },
      ),
    );
  }
}

class _MatchView extends StatelessWidget {
  const _MatchView({required this.bootstrap, required this.fixture, required this.fixtures, required this.live});
  final Bootstrap bootstrap;
  final Fixture fixture;
  final List<Fixture> fixtures;
  final LiveEvent? live;

  @override
  Widget build(BuildContext context) {
    final b = bootstrap;
    final f = fixture;
    final c = AppColors.of(context);
    final score = f.started ? '${f.teamHScore ?? 0} – ${f.teamAScore ?? 0}' : Fmt.time(f.kickoff);
    final status = switch (f.status) {
      FixtureStatus.live => "LIVE · ${f.minutes}'",
      FixtureStatus.provisional => 'Full time · bonus provisional',
      FixtureStatus.finished => 'Full time',
      FixtureStatus.unscheduled => 'Date to be confirmed',
      FixtureStatus.scheduled => Fmt.kickoff(f.kickoff),
    };
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('${b.teamShort(f.teamH)} v ${b.teamShort(f.teamA)}'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(150),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.l),
                child: Row(children: [
                  Expanded(child: _TeamHead(name: b.team(f.teamH)?.name ?? '—', short: b.teamShort(f.teamH))),
                  Column(children: [
                    Text(score, key: const Key('match_score'), style: Theme.of(context).textTheme.headlineMedium),
                    Text(status, style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w700)),
                  ]),
                  Expanded(child: _TeamHead(name: b.team(f.teamA)?.name ?? '—', short: b.teamShort(f.teamA))),
                ]),
              ),
              const TabBar(tabs: [
                Tab(key: Key('match_tab_facts'), text: 'Facts'),
                Tab(key: Key('match_tab_lineups'), text: 'Line-ups'),
                Tab(key: Key('match_tab_stats'), text: 'Stats'),
              ]),
            ]),
          ),
        ),
        body: TabBarView(children: [
          _FactsTab(b: b, f: f, live: live),
          _LineupsTab(b: b, f: f, live: live),
          _StatsTab(b: b, f: f, fixtures: fixtures, live: live),
        ]),
      ),
    );
  }
}

class _TeamHead extends StatelessWidget {
  const _TeamHead({required this.name, required this.short});
  final String name;
  final String short;

  @override
  Widget build(BuildContext context) => Column(children: [
        TeamBadge(short, size: 48),
        const SizedBox(height: 6),
        Text(name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ]);
}

Widget _label(BuildContext context, String s) => Padding(
      padding: const EdgeInsets.only(top: Gap.l, bottom: Gap.s),
      child: Text(s.toUpperCase(),
          style: TextStyle(
              fontSize: 11.5, fontWeight: FontWeight.w900, letterSpacing: 0.6, color: AppColors.of(context).muted)),
    );

// ------------------------------------------------------------------ facts
class _FactsTab extends StatelessWidget {
  const _FactsTab({required this.b, required this.f, required this.live});
  final Bootstrap b;
  final Fixture f;
  final LiveEvent? live;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    String name(int el) => b.player(el)?.webName ?? '#$el';

    // Events: (icon, home text, away text) per identifier.
    const kinds = [
      ('goals_scored', 'Goals', Icons.sports_soccer_rounded),
      ('assists', 'Assists', Icons.assistant_rounded),
      ('own_goals', 'Own goals', Icons.replay_rounded),
      ('penalties_saved', 'Penalties saved', Icons.back_hand_rounded),
      ('penalties_missed', 'Penalties missed', Icons.close_rounded),
      ('yellow_cards', 'Yellow cards', Icons.style_rounded),
      ('red_cards', 'Red cards', Icons.style_rounded),
      ('saves', 'Saves', Icons.sports_handball_rounded),
      ('bonus', 'Bonus points', Icons.star_rounded),
    ];
    final events = [
      for (final k in kinds)
        if (f.stat(k.$1) case final s? when s.home.isNotEmpty || s.away.isNotEmpty) (k, s)
    ];
    final bps = f.stat('bps');
    final topBps = bps == null
        ? const <({int element, int value, bool home})>[]
        : ([
            for (final x in bps.home) (element: x.element, value: x.value, home: true),
            for (final x in bps.away) (element: x.element, value: x.value, home: false),
          ]..sort((a, b) => b.value.compareTo(a.value)))
            .take(5)
            .toList();
    final ev = f.event == null ? null : b.eventById(f.event!);

    return ListView(
      key: const Key('match_facts'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        _label(context, 'Match details'),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(children: [
            _detail(Icons.event_rounded, 'Kick-off', f.kickoff == null ? 'To be confirmed' : Fmt.dateTime(f.kickoff)),
            _detail(Icons.calendar_view_week_rounded, 'Gameweek', ev?.name ?? '—'),
            _detail(Icons.stadium_rounded, 'Home side', b.team(f.teamH)?.name ?? '—'),
            _detail(Icons.speed_rounded, 'FPL difficulty',
                '${b.teamShort(f.teamH)} ${f.teamHDifficulty} · ${b.teamShort(f.teamA)} ${f.teamADifficulty}'),
            if (f.started) _detail(Icons.timer_outlined, 'Minutes played', "${f.minutes}'"),
            if (f.provisionalStartTime) _detail(Icons.info_outline_rounded, 'Kick-off time', 'Provisional'),
          ]),
        ),
        if (!f.started) ...[
          _label(context, 'Events'),
          AppCard(
            child: Text('Goals, cards and bonus points appear here once the match kicks off.',
                style: TextStyle(color: c.muted)),
          ),
        ] else ...[
          _label(context, 'Events'),
          if (events.isEmpty)
            AppCard(child: Text('No events yet.', style: TextStyle(color: c.muted)))
          else
            AppCard(
              child: Column(children: [
                for (final (k, s) in events)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(children: [
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(k.$3,
                            size: 15,
                            color: k.$1 == 'red_cards'
                                ? c.danger
                                : k.$1 == 'yellow_cards'
                                    ? const Color(0xFFF2C200)
                                    : c.muted),
                        const SizedBox(width: 4),
                        Text(k.$2.toUpperCase(),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: c.muted)),
                      ]),
                      const SizedBox(height: 4),
                      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(
                          child: Text(
                              s.home.map((e) => '${name(e.element)}${e.value > 1 ? ' ×${e.value}' : ''}').join('\n'),
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: Gap.xl),
                        Expanded(
                          child: Text(
                              s.away.map((e) => '${name(e.element)}${e.value > 1 ? ' ×${e.value}' : ''}').join('\n'),
                              style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ]),
                  ),
              ]),
            ),
          if (topBps.isNotEmpty) ...[
            _label(context, 'Bonus points system (top 5)'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (final x in topBps)
                  ListTile(
                    dense: true,
                    onTap: () => context.push('/player/${x.element}'),
                    leading: TeamBadge(b.teamShort(x.home ? f.teamH : f.teamA), size: 22),
                    title: Text(name(x.element), style: const TextStyle(fontWeight: FontWeight.w700)),
                    trailing: Text('${x.value}', style: const TextStyle(fontWeight: FontWeight.w900)),
                  ),
              ]),
            ),
          ],
          if (!f.finished)
            Padding(
              padding: const EdgeInsets.only(top: Gap.m),
              child: Text('Live data is provisional until FPL confirms the result.',
                  style: TextStyle(fontSize: 11.5, color: c.muted)),
            ),
        ],
      ],
    );
  }

  Widget _detail(IconData icon, String label, String value) => ListTile(
        dense: true,
        leading: Icon(icon, size: 20),
        title: Text(label),
        trailing: Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
      );
}

// ---------------------------------------------------------------- line-ups
class _LineupsTab extends StatelessWidget {
  const _LineupsTab({required this.b, required this.f, required this.live});
  final Bootstrap b;
  final Fixture f;
  final LiveEvent? live;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    if (!f.started || live == null) {
      // Before kick-off: official availability news for both squads.
      List<Player> flagged(int team) =>
          b.players.where((p) => p.teamId == team && p.isFlagged && !p.removed).toList();
      return ListView(
        key: const Key('match_lineups'),
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
        children: [
          AppCard(
            child: Text(
                f.started
                    ? 'Loading line-ups…'
                    : 'Line-ups are confirmed about an hour before kick-off and appear here once the match starts. Team news from FPL:',
                style: TextStyle(color: c.muted)),
          ),
          for (final team in [f.teamH, f.teamA]) ...[
            _label(context, '${b.team(team)?.name ?? ''} team news'),
            if (flagged(team).isEmpty)
              AppCard(child: Text('No flagged players.', style: TextStyle(color: c.muted)))
            else
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final p in flagged(team))
                    ListTile(
                      dense: true,
                      onTap: () => context.push('/player/${p.id}'),
                      title: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(p.news.isEmpty ? 'Unavailable' : p.news),
                      trailing: p.chanceNextRound == null ? null : Text('${p.chanceNextRound}%'),
                    ),
                ]),
              ),
          ],
        ],
      );
    }

    ({List<(Player, LiveElement)> xi, List<(Player, LiveElement)> subs}) side(int team) {
      final played = <(Player, LiveElement)>[
        for (final p in b.players.where((p) => p.teamId == team))
          if (live![p.id] case final e? when e.fixtureIds.contains(f.id) && e.minutesIn(f.id) > 0) (p, e)
      ]..sort((a, c) {
          final pos = a.$1.positionId.compareTo(c.$1.positionId);
          return pos != 0 ? pos : c.$2.minutesIn(f.id).compareTo(a.$2.minutesIn(f.id));
        });
      // FPL reports starts per gameweek; in a double gameweek fall back to
      // minutes (a starter plays at least as long as the bench players).
      bool started((Player, LiveElement) x) => x.$2.starts > 0;
      return (xi: played.where(started).toList(), subs: played.where((x) => !started(x)).toList());
    }

    final h = side(f.teamH), a = side(f.teamA);
    Widget list(List<(Player, LiveElement)> l) => Column(children: [
          for (final (p, e) in l)
            InkWell(
              onTap: () => context.push('/player/${p.id}'),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
                child: Row(children: [
                  SizedBox(
                    width: 34,
                    child: Text(b.positionShort(p.positionId),
                        style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w900, color: c.muted)),
                  ),
                  Expanded(
                    child: Text(p.webName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                  Text("${e.minutesIn(f.id)}'", style: TextStyle(fontSize: 11.5, color: c.muted)),
                  const SizedBox(width: 6),
                  SizedBox(
                    width: 26,
                    child: Text('${e.pointsIn(f.id)}',
                        textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 13)),
                  ),
                ]),
              ),
            ),
        ]);

    Widget team(int id, ({List<(Player, LiveElement)> xi, List<(Player, LiveElement)> subs}) s) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            TeamBadge(b.teamShort(id), size: 24),
            const SizedBox(width: Gap.s),
            Expanded(
                child: Text(b.team(id)?.name ?? '',
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
          ]),
          _label(context, 'Starting XI (${s.xi.length})'),
          AppCard(padding: const EdgeInsets.all(Gap.s), child: list(s.xi)),
          _label(context, 'Substitutes used (${s.subs.length})'),
          s.subs.isEmpty
              ? AppCard(child: Text('None yet.', style: TextStyle(color: c.muted)))
              : AppCard(padding: const EdgeInsets.all(Gap.s), child: list(s.subs)),
        ]);

    return ListView(
      key: const Key('match_lineups'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        team(f.teamH, h),
        const SizedBox(height: Gap.l),
        team(f.teamA, a),
        const SizedBox(height: Gap.m),
        Text(
            'Players who featured, with minutes and FPL points in this match. Unused substitutes are not published by FPL.',
            style: TextStyle(fontSize: 11.5, color: c.muted)),
      ],
    );
  }
}

// ------------------------------------------------------------------- stats
class _StatsTab extends StatelessWidget {
  const _StatsTab({required this.b, required this.f, required this.fixtures, required this.live});
  final Bootstrap b;
  final Fixture f;
  final List<Fixture> fixtures;
  final LiveEvent? live;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    int sum(String id, bool home) {
      final s = f.stat(id);
      if (s == null) return 0;
      return (home ? s.home : s.away).fold(0, (a, e) => a + e.value);
    }

    double teamX(int team, double Function(LiveElement) read) {
      if (live == null) return 0;
      return b.players
          .where((p) => p.teamId == team)
          .map((p) => live![p.id])
          .whereType<LiveElement>()
          .where((e) => e.fixtureIds.contains(f.id) && e.fixtureIds.length == 1)
          .fold(0.0, (a, e) => a + read(e));
    }

    final stats = <(String, num, num, int)>[
      ('Goals', f.teamHScore ?? 0, f.teamAScore ?? 0, 0),
      if (live != null) ...[
        ('Expected goals (xG)', teamX(f.teamH, (e) => e.expectedGoals), teamX(f.teamA, (e) => e.expectedGoals), 2),
        ('Expected assists (xA)', teamX(f.teamH, (e) => e.expectedAssists), teamX(f.teamA, (e) => e.expectedAssists), 2),
        ('Defensive contributions', teamX(f.teamH, (e) => e.defensiveContribution.toDouble()),
            teamX(f.teamA, (e) => e.defensiveContribution.toDouble()), 0),
      ],
      ('Assists', sum('assists', true), sum('assists', false), 0),
      ('Saves', sum('saves', true), sum('saves', false), 0),
      ('Yellow cards', sum('yellow_cards', true), sum('yellow_cards', false), 0),
      ('Red cards', sum('red_cards', true), sum('red_cards', false), 0),
      ('Bonus points', sum('bonus', true), sum('bonus', false), 0),
      ('BPS total', sum('bps', true), sum('bps', false), 0),
    ];

    // Head-to-head this season, excluding this match.
    final meetings = fixtures
        .where((x) =>
            x.id != f.id &&
            x.teamHScore != null &&
            (x.finished || x.finishedProvisional) &&
            ((x.teamH == f.teamH && x.teamA == f.teamA) || (x.teamH == f.teamA && x.teamA == f.teamH)))
        .toList();

    final cutoff = f.kickoff ?? DateTime.now();
    List<Fixture> recent(int team) => (fixtures
            .where((x) =>
                x.involves(team) &&
                x.id != f.id &&
                x.teamHScore != null &&
                (x.finished || x.finishedProvisional) &&
                (x.kickoff?.isBefore(cutoff) ?? false))
            .toList()
          ..sort((a, z) => z.kickoff!.compareTo(a.kickoff!)))
        .take(5)
        .toList();

    final table = computeTeamTable(b, fixtures);
    final home = computeTeamTable(b, fixtures, venue: TableVenue.home);
    final away = computeTeamTable(b, fixtures, venue: TableVenue.away);
    TeamFormRow? row(List<TeamFormRow> t, int id) => t.where((r) => r.team.id == id).firstOrNull;
    int pos(int id) => table.indexWhere((r) => r.team.id == id) + 1;

    return ListView(
      key: const Key('match_stats'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
      children: [
        if (f.started) ...[
          _label(context, 'Match statistics'),
          AppCard(
            child: Column(children: [
              for (final s in stats) _StatBar(label: s.$1, home: s.$2, away: s.$3, decimals: s.$4),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Possession and shots are not published by FPL. xG / xA are summed from player data.',
                style: TextStyle(fontSize: 11, color: c.muted)),
          ),
        ],
        _label(context, 'Head to head · recent meetings'),
        if (meetings.isEmpty)
          AppCard(
            child: Text(
                'No other meeting between these clubs so far this season. FPL only publishes the current season, so earlier seasons are not available.',
                style: TextStyle(color: c.muted)),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final m in meetings)
                ListTile(
                  dense: true,
                  onTap: () => context.push('/match/${m.id}'),
                  title: Text(
                      '${b.teamShort(m.teamH)} ${m.teamHScore} – ${m.teamAScore} ${b.teamShort(m.teamA)}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                  trailing: Text(Fmt.date(m.kickoff), style: TextStyle(color: c.muted, fontSize: 12)),
                ),
            ]),
          ),
        _label(context, 'Form guide · last 5'),
        AppCard(
          child: Column(children: [
            for (final t in [f.teamH, f.teamA])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(children: [
                  TeamBadge(b.teamShort(t), size: 24),
                  const SizedBox(width: Gap.s),
                  SizedBox(
                      width: 44,
                      child: Text(b.teamShort(t), style: const TextStyle(fontWeight: FontWeight.w900))),
                  Expanded(
                    child: Wrap(spacing: 4, children: [
                      for (final m in recent(t).reversed) _FormDot(team: t, fixture: m, bootstrap: b),
                    ]),
                  ),
                ]),
              ),
          ]),
        ),
        _label(context, 'This season'),
        AppCard(
          key: const Key('match_season'),
          child: Column(children: [
            Row(children: [
              const Expanded(child: SizedBox()),
              Expanded(
                  child: Text(b.teamShort(f.teamH),
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900))),
              Expanded(
                  child: Text(b.teamShort(f.teamA),
                      textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w900))),
            ]),
            const Divider(),
            for (final r in <(String, String, String)>[
              ('Position', '${pos(f.teamH)}', '${pos(f.teamA)}'),
              ('Points', '${row(table, f.teamH)?.points ?? 0}', '${row(table, f.teamA)?.points ?? 0}'),
              ('Played', '${row(table, f.teamH)?.played ?? 0}', '${row(table, f.teamA)?.played ?? 0}'),
              ('W-D-L', _wdl(row(table, f.teamH)), _wdl(row(table, f.teamA))),
              ('Goals for', '${row(table, f.teamH)?.gf ?? 0}', '${row(table, f.teamA)?.gf ?? 0}'),
              ('Goals against', '${row(table, f.teamH)?.ga ?? 0}', '${row(table, f.teamA)?.ga ?? 0}'),
              ('Clean sheets', '${row(table, f.teamH)?.cleanSheets ?? 0}', '${row(table, f.teamA)?.cleanSheets ?? 0}'),
              ('Home / away form', 'Home ${_wdl(row(home, f.teamH))}', 'Away ${_wdl(row(away, f.teamA))}'),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  Expanded(child: Text(r.$1, style: TextStyle(color: c.muted, fontSize: 12.5))),
                  Expanded(
                      child: Text(r.$2, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
                  Expanded(
                      child: Text(r.$3, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w800))),
                ]),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Table calculated from official FPL results.', style: TextStyle(fontSize: 11, color: c.muted)),
        ),
      ],
    );
  }

  static String _wdl(TeamFormRow? r) => r == null ? '—' : '${r.won}-${r.drawn}-${r.lost}';
}

class _FormDot extends StatelessWidget {
  const _FormDot({required this.team, required this.fixture, required this.bootstrap});
  final int team;
  final Fixture fixture;
  final Bootstrap bootstrap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final f = fixture;
    final home = f.isHome(team);
    final us = home ? f.teamHScore! : f.teamAScore!;
    final them = home ? f.teamAScore! : f.teamHScore!;
    final (r, color) = us > them ? ('W', c.success) : us < them ? ('L', c.danger) : ('D', c.muted);
    return Tooltip(
      message: '${home ? 'v' : '@'} ${bootstrap.teamShort(f.opponentOf(team))} $us-$them',
      child: Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
        child: Text(r, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900)),
      ),
    );
  }
}

class _StatBar extends StatelessWidget {
  const _StatBar({required this.label, required this.home, required this.away, this.decimals = 0});
  final String label;
  final num home;
  final num away;
  final int decimals;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final total = home + away;
    final hf = total == 0 ? 0.5 : home / total;
    String fmt(num v) => decimals == 0 ? '${v.round()}' : v.toStringAsFixed(decimals);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(children: [
        Row(children: [
          Text(fmt(home), style: const TextStyle(fontWeight: FontWeight.w900)),
          Expanded(
              child: Text(label,
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: c.muted, fontWeight: FontWeight.w700))),
          Text(fmt(away), style: const TextStyle(fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 7,
            child: Row(children: [
              Expanded(flex: (hf * 1000).round().clamp(1, 999), child: Container(color: scheme.primary)),
              const SizedBox(width: 2),
              Expanded(flex: ((1 - hf) * 1000).round().clamp(1, 999), child: Container(color: c.highlight)),
            ]),
          ),
        ),
      ]),
    );
  }
}
