import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_providers.dart';
import '../../ads/reward_gate.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/history.dart';
import '../../data/models/league.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/favourites.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';
import 'managers_compare_screen.dart';

/// How many managers are analysed for months / movement / race. Every one
/// needs its own history request, so this stays modest.
const kLeagueAnalysisLimit = 50;

/// Points scored in [events] by each manager, ranked (ties share a rank).
List<({int entry, int points, int rank})> rankByEvents(
    Map<int, EntryHistory> histories, Set<int> events) {
  final list = [
    for (final e in histories.entries)
      (entry: e.key, points: e.value.current.where((h) => events.contains(h.event)).fold(0, (a, h) => a + h.points - h.transfersCost))
  ]..sort((a, b) => b.points.compareTo(a.points));
  final out = <({int entry, int points, int rank})>[];
  for (var i = 0; i < list.length; i++) {
    final rank = i > 0 && list[i].points == list[i - 1].points ? out[i - 1].rank : i + 1;
    out.add((entry: list[i].entry, points: list[i].points, rank: rank));
  }
  return out;
}

/// League rank of each manager after [gw], from cumulative totals.
Map<int, int> ranksAt(Map<int, EntryHistory> histories, int gw) {
  int totalAt(EntryHistory h) {
    final upTo = h.current.where((x) => x.event <= gw);
    return upTo.isEmpty ? 0 : upTo.reduce((a, b) => a.event > b.event ? a : b).totalPoints;
  }

  final list = [for (final e in histories.entries) (e.key, totalAt(e.value))]
    ..sort((a, b) => b.$2.compareTo(a.$2));
  final out = <int, int>{};
  for (var i = 0; i < list.length; i++) {
    out[list[i].$1] = i > 0 && list[i].$2 == list[i - 1].$2 ? out[list[i - 1].$1]! : i + 1;
  }
  return out;
}

class LeagueScreen extends ConsumerStatefulWidget {
  const LeagueScreen({super.key, required this.leagueId, this.h2h = false});
  final int leagueId;
  final bool h2h;

  @override
  ConsumerState<LeagueScreen> createState() => _LeagueScreenState();
}

class _LeagueScreenState extends ConsumerState<LeagueScreen> {
  final List<StandingRow> _rows = [];
  LeagueInfo? _league;
  List<NewEntry> _newEntries = const [];
  int _page = 0;
  bool _hasNext = true;
  bool _loading = false;
  Object? _error;
  DateTime? _fetchedAt;
  bool _offline = false;
  String _filter = '';

  /// Selected monthly phases; empty = overall. One phase is served by FPL,
  /// several are added up from the managers' histories.
  Set<int> _phases = {};
  bool _selecting = false;
  final Set<int> _selected = {};

  int get _apiPhase => _phases.length == 1 ? _phases.first : 1;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _loadMore({bool reset = false}) async {
    if (_loading) return;
    if (reset) {
      _rows.clear();
      _page = 0;
      _hasNext = true;
    }
    if (!_hasNext) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(repositoryProvider);
      final next = _page + 1;
      final res = widget.h2h
          ? await repo.h2hStandings(widget.leagueId, page: next, force: reset)
          : await repo.classicStandings(widget.leagueId, page: next, phase: _apiPhase, force: reset);
      if (!mounted) return;
      setState(() {
        _league = res.data.league;
        _rows.addAll(res.data.rows);
        if (next == 1) _newEntries = res.data.newEntries;
        _page = next;
        _hasNext = res.data.hasNext;
        _fetchedAt = res.fetchedAt;
        _offline = res.offline;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setPhases(Set<int> p) {
    final reload = (p.length == 1 ? p.first : 1) != _apiPhase;
    setState(() => _phases = p);
    if (reload) _loadMore(reset: true);
  }

  int get _maxCompare =>
      ref.read(rewardProvider).isUnlocked(RewardFeature.extraLeagueCompare) ? 6 : 2;

  Future<void> _toggleSelect(int entry) async {
    if (_selected.contains(entry)) {
      setState(() => _selected.remove(entry));
      return;
    }
    if (_selected.length >= _maxCompare) {
      if (_maxCompare < 6) {
        await offerReward(context, ref, RewardFeature.extraLeagueCompare);
        if (!mounted || _selected.length >= _maxCompare) return;
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('You can compare up to 6 managers.')));
        return;
      }
    }
    setState(() => _selected.add(entry));
  }

  /// Managers analysed for months / movement / race: the first loaded page(s).
  List<int> get _analysisIds => [for (final r in _rows.take(kLeagueAnalysisLimit)) r.entry];

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).managerId;
    final title = _league?.name ?? 'League';
    final kind = widget.h2h ? FavouriteKind.h2h : FavouriteKind.classic;
    final tabs = <(String, Widget)>[
      ('Standings', _buildStandings(me)),
      if (widget.h2h) ('Matches', _H2hMatches(leagueId: widget.leagueId, me: me)),
      ('Race', _RaceTab(ids: _analysisIds, rows: _rows, me: me, partial: _hasNext)),
      if (!widget.h2h) ('Movement', _MovementTab(ids: _analysisIds, rows: _rows, me: me, partial: _hasNext)),
    ];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          actions: [
            IconButton(
              key: const Key('league_compare_mode'),
              tooltip: _selecting ? 'Cancel compare' : 'Compare managers',
              onPressed: () => setState(() {
                _selecting = !_selecting;
                _selected.clear();
              }),
              icon: Icon(_selecting ? Icons.close_rounded : Icons.compare_arrows_rounded),
            ),
            FavouriteButton(Favourite(kind, widget.leagueId, _league?.name ?? 'League ${widget.leagueId}')),
          ],
          bottom: TabBar(tabs: [for (final t in tabs) Tab(key: Key('league_tab_${t.$1.toLowerCase()}'), text: t.$1)]),
        ),
        floatingActionButton: _selecting && _selected.length >= 2
            ? FloatingActionButton.extended(
                key: const Key('league_compare_go'),
                onPressed: () => context.push('/managers/compare?ids=${_selected.join(',')}'),
                icon: const Icon(Icons.compare_arrows_rounded),
                label: Text('Compare ${_selected.length}'),
              )
            : null,
        body: TabBarView(children: [for (final t in tabs) t.$2]),
      ),
    );
  }

  Widget _phaseBar(Bootstrap b) {
    final current = b.currentGw ?? 0;
    final months = b.phases.where((p) => p.isMonth && p.startEvent <= math.max(current, 1)).toList();
    if (months.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 44,
      child: ListView(
        key: const Key('league_phases'),
        scrollDirection: Axis.horizontal,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: const Text('Overall'),
              selected: _phases.isEmpty,
              onSelected: (_) => _setPhases({}),
            ),
          ),
          for (final m in months)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilterChip(
                key: Key('phase_${m.id}'),
                label: Text(m.name),
                selected: _phases.contains(m.id),
                onSelected: (on) => _setPhases(on ? {..._phases, m.id} : ({..._phases}..remove(m.id))),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildStandings(int? me) {
    if (_rows.isEmpty && _loading) return const ListSkeleton();
    if (_rows.isEmpty && _error != null) {
      final e = ApiException.from(_error!);
      return ErrorView(
        error: e.kind == ApiErrorKind.notFound
            ? const ApiException(ApiErrorKind.notFound,
                'This league was not found. Check the ID and the league type (classic or head-to-head).')
            : e,
        onRetry: () => _loadMore(reset: true),
      );
    }
    final b = ref.watch(bootstrapProvider).value?.data;
    if (_rows.isEmpty && _phases.isEmpty) {
      return const EmptyView(
          icon: Icons.group_off_rounded,
          title: 'No standings yet',
          message: 'Standings appear after the first gameweek this league scores.');
    }
    final c = AppColors.of(context);

    // Several months: add the points up from each manager's history.
    Map<int, ({int points, int rank})>? multi;
    var multiLoading = false;
    if (_phases.length > 1 && b != null) {
      final events = <int>{
        for (final p in b.phases.where((p) => _phases.contains(p.id)))
          for (var e = p.startEvent; e <= p.stopEvent; e++) e
      };
      final h = ref.watch(leagueHistoriesProvider(_analysisIds.join(',')));
      if (h.hasValue) {
        multi = {for (final r in rankByEvents(h.value!, events)) r.entry: (points: r.points, rank: r.rank)};
      } else {
        multiLoading = true;
      }
    }

    var rows = _filter.isEmpty
        ? _rows.toList()
        : _rows
            .where((r) =>
                r.entryName.toLowerCase().contains(_filter.toLowerCase()) ||
                r.playerName.toLowerCase().contains(_filter.toLowerCase()))
            .toList();
    if (multi != null) {
      rows = rows.where((r) => multi!.containsKey(r.entry)).toList()
        ..sort((a, b) => multi![a.entry]!.rank.compareTo(multi[b.entry]!.rank));
    }
    final paging = multi == null && _filter.isEmpty;

    return RefreshIndicator(
      onRefresh: () => _loadMore(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && paging) _loadMore();
          return false;
        },
        child: ListView.builder(
          key: const Key('league_standings'),
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, 96),
          itemCount: rows.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (_offline && _fetchedAt != null) OfflineBanner(fetchedAt: _fetchedAt!),
                if (!widget.h2h && b != null) _phaseBar(b),
                if (_phases.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: Text(
                      multiLoading
                          ? 'Adding up the selected months…'
                          : 'Combined months for the top ${_analysisIds.length} managers (calculated from their gameweek scores minus hits).',
                      style: TextStyle(fontSize: 11.5, color: c.muted),
                    ),
                  ),
                if (_selecting)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.s),
                    child: AppCard(
                      color: c.highlight,
                      padding: const EdgeInsets.all(Gap.m),
                      child: Text(
                        'Select managers to compare (${_selected.length}/$_maxCompare)'
                        '${_maxCompare < 6 ? ' · watch a short ad to compare up to 6' : ''}',
                        style: TextStyle(fontWeight: FontWeight.w800, color: c.onHighlight),
                      ),
                    ),
                  ),
                if (_newEntries.isNotEmpty && _phases.isEmpty) _NewEntriesCard(entries: _newEntries),
                TextField(
                  decoration: const InputDecoration(
                      hintText: 'Search loaded managers', prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _filter = v),
                ),
                const SizedBox(height: Gap.m),
                Row(children: [
                  if (_selecting) const SizedBox(width: 40),
                  SizedBox(width: 52, child: Text('RANK', style: _head(c))),
                  Expanded(child: Text('MANAGER', style: _head(c))),
                  SizedBox(
                      width: 48,
                      child: Text(widget.h2h ? 'W-D-L' : (_phases.isEmpty ? 'GW' : 'LAST'),
                          textAlign: TextAlign.right, style: _head(c))),
                  SizedBox(
                      width: 56,
                      child: Text(widget.h2h ? 'PTS' : (_phases.isEmpty ? 'TOTAL' : 'MONTH'),
                          textAlign: TextAlign.right, style: _head(c))),
                ]),
                const SizedBox(height: Gap.xs),
                if (rows.isEmpty && !_loading)
                  const Padding(
                    padding: EdgeInsets.all(Gap.xl),
                    child: Center(child: Text('No scores for this period yet.')),
                  ),
              ]);
            }
            if (i == rows.length + 1) {
              if (_error != null) {
                return ErrorView(error: _error!, compact: true, onRetry: _loadMore);
              }
              if (_loading || multiLoading) {
                return const Padding(
                  padding: EdgeInsets.all(Gap.l),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return _hasNext && paging
                  ? TextButton(onPressed: _loadMore, child: const Text('Load more'))
                  : const SizedBox(height: Gap.l);
            }
            final r = rows[i - 1];
            final mine = r.entry == me;
            final m = multi?[r.entry];
            return Material(
              color: mine ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                key: Key('standing_${r.entry}'),
                borderRadius: BorderRadius.circular(10),
                onTap: _selecting ? () => _toggleSelect(r.entry) : () => context.push('/manager/${r.entry}'),
                onLongPress: () {
                  if (!_selecting) setState(() => _selecting = true);
                  _toggleSelect(r.entry);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Row(children: [
                    if (_selecting)
                      SizedBox(
                        width: 40,
                        child: Checkbox(
                          value: _selected.contains(r.entry),
                          onChanged: (_) => _toggleSelect(r.entry),
                        ),
                      ),
                    SizedBox(
                      width: 52,
                      child: Row(children: [
                        Flexible(
                          child: Text(Fmt.rank(m?.rank ?? r.rank),
                              maxLines: 1, style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        if (m == null) RankChange(r.rankChange, size: 12),
                      ]),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.entryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(
                            r.lastRank > 0 && m == null && _phases.isEmpty
                                ? '${r.playerName} · was ${Fmt.rank(r.lastRank)}'
                                : r.playerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.muted)),
                      ]),
                    ),
                    SizedBox(
                      width: 48,
                      child: Text(
                        widget.h2h
                            ? '${r.matchesWon ?? 0}-${r.matchesDrawn ?? 0}-${r.matchesLost ?? 0}'
                            : '${r.eventTotal ?? 0}',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12.5),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text(Fmt.number(m?.points ?? r.total),
                          textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900)),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  TextStyle _head(AppColors c) =>
      TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted, letterSpacing: 0.5);
}

class _NewEntriesCard extends StatelessWidget {
  const _NewEntriesCard({required this.entries});
  final List<NewEntry> entries;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.m),
      child: AppCard(
        key: const Key('league_new_entries'),
        padding: EdgeInsets.zero,
        child: ExpansionTile(
          shape: const Border(),
          leading: const Icon(Icons.person_add_alt_1_rounded),
          title: Text('New entries (${entries.length}${entries.length >= 50 ? '+' : ''})',
              style: const TextStyle(fontWeight: FontWeight.w800)),
          subtitle: Text('Joined recently — ranked after the next gameweek',
              style: TextStyle(fontSize: 12, color: c.muted)),
          children: [
            for (final e in entries.take(50))
              ListTile(
                dense: true,
                title: Text(e.entryName, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(e.playerName),
                trailing: Text(Fmt.date(e.joined), style: TextStyle(fontSize: 11.5, color: c.muted)),
                onTap: () => context.push('/manager/${e.entry}'),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Where was everyone at GW x?" — league rank then vs now.
class _MovementTab extends ConsumerStatefulWidget {
  const _MovementTab({required this.ids, required this.rows, required this.me, required this.partial});
  final List<int> ids;
  final List<StandingRow> rows;
  final int? me;
  final bool partial;

  @override
  ConsumerState<_MovementTab> createState() => _MovementTabState();
}

class _MovementTabState extends ConsumerState<_MovementTab> with AutomaticKeepAliveClientMixin {
  int? _from;
  int? _to;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.ids.isEmpty) return const ListSkeleton();
    final c = AppColors.of(context);
    final h = ref.watch(leagueHistoriesProvider(widget.ids.join(',')));
    return AsyncView(
      value: h,
      onRetry: () => ref.invalidate(leagueHistoriesProvider(widget.ids.join(','))),
      data: (hist) {
        final events = {for (final x in hist.values) for (final g in x.current) g.event}.toList()..sort();
        if (events.length < 2) {
          return const EmptyView(icon: Icons.timeline_rounded, title: 'Not enough gameweeks yet');
        }
        final to = _to ?? events.last;
        final from = (_from ?? math.max(events.first, to - 1)).clamp(events.first, to);
        final a = ranksAt(hist, from);
        final z = ranksAt(hist, to);
        final names = {for (final r in widget.rows) r.entry: r};
        final ids = z.keys.toList()..sort((x, y) => z[x]!.compareTo(z[y]!));
        DropdownButton<int> pick(int value, ValueChanged<int> on, Key key) => DropdownButton<int>(
              key: key,
              value: value,
              underline: const SizedBox.shrink(),
              items: [for (final e in events) DropdownMenuItem(value: e, child: Text('GW$e'))],
              onChanged: (v) => v == null ? null : on(v),
            );
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, 96),
          children: [
            AppCard(
              child: Row(children: [
                const Text('From', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: Gap.s),
                pick(from, (v) => setState(() => _from = v), const Key('move_from')),
                const Spacer(),
                const Icon(Icons.arrow_forward_rounded),
                const Spacer(),
                const Text('To', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: Gap.s),
                pick(to, (v) => setState(() => _to = v), const Key('move_to')),
              ]),
            ),
            if (widget.partial)
              Padding(
                padding: const EdgeInsets.only(top: Gap.s),
                child: Text(
                    'Ranks are worked out among the top ${widget.ids.length} managers loaded in this league.',
                    style: TextStyle(fontSize: 11.5, color: c.muted)),
              ),
            const SizedBox(height: Gap.m),
            for (final id in ids)
              Container(
                key: Key('move_$id'),
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: 10),
                decoration: BoxDecoration(
                  color: id == widget.me ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : c.card,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.cardBorder),
                ),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(names[id]?.entryName ?? 'Manager $id',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text('GW$from: ${a[id] ?? '—'}  →  GW$to: ${z[id]}',
                          style: TextStyle(fontSize: 12, color: c.muted)),
                    ]),
                  ),
                  if (a[id] != null) RankChange(a[id]! - z[id]!),
                  const SizedBox(width: 6),
                  Text('${z[id]}', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                ]),
              ),
          ],
        );
      },
    );
  }
}

/// Animated bar-chart race of cumulative points, gameweek by gameweek.
class _RaceTab extends ConsumerStatefulWidget {
  const _RaceTab({required this.ids, required this.rows, required this.me, required this.partial});
  final List<int> ids;
  final List<StandingRow> rows;
  final int? me;
  final bool partial;

  @override
  ConsumerState<_RaceTab> createState() => _RaceTabState();
}

class _RaceTabState extends ConsumerState<_RaceTab> with AutomaticKeepAliveClientMixin {
  static const _size = 10;
  int? _gw;
  Timer? _timer;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _play(int first, int last) {
    _timer?.cancel();
    setState(() => _gw = first);
    _timer = Timer.periodic(const Duration(milliseconds: 900), (t) {
      if (!mounted) return t.cancel();
      if ((_gw ?? last) >= last) {
        t.cancel();
        setState(() {});
        return;
      }
      setState(() => _gw = (_gw ?? first) + 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // The race follows the current top 10 (plus you, if you are further down).
    final ids = <int>[
      ...widget.ids.take(_size),
      if (widget.me != null && widget.ids.contains(widget.me) && !widget.ids.take(_size).contains(widget.me)) widget.me!,
    ];
    if (ids.isEmpty) return const ListSkeleton();
    final h = ref.watch(leagueHistoriesProvider(ids.join(',')));
    final c = AppColors.of(context);
    return AsyncView(
      value: h,
      onRetry: () => ref.invalidate(leagueHistoriesProvider(ids.join(','))),
      data: (hist) {
        final events = {for (final x in hist.values) for (final g in x.current) g.event}.toList()..sort();
        if (events.isEmpty) return const EmptyView(icon: Icons.flag_rounded, title: 'The race starts after GW1');
        final gw = (_gw ?? events.last).clamp(events.first, events.last);
        int totalAt(int id) {
          final upTo = hist[id]?.current.where((x) => x.event <= gw) ?? const <GwHistory>[];
          return upTo.isEmpty ? 0 : upTo.reduce((a, b) => a.event > b.event ? a : b).totalPoints;
        }

        final order = hist.keys.toList()..sort((a, b) => totalAt(b).compareTo(totalAt(a)));
        final maxV = math.max(1, totalAt(order.first));
        final minV = math.max(0, totalAt(order.last) - (maxV - totalAt(order.last)) * 0.4);
        final names = {for (final r in widget.rows) r.entry: r.entryName};
        final playing = _timer?.isActive ?? false;
        const barH = 34.0;
        return ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, 96),
          children: [
            Row(children: [
              Text('GW$gw', key: const Key('race_gw'), style: Theme.of(context).textTheme.headlineSmall),
              const Spacer(),
              FilledButton.icon(
                key: const Key('race_play'),
                onPressed: () {
                  if (playing) {
                    _timer?.cancel();
                    setState(() {});
                  } else {
                    _play(events.first, events.last);
                  }
                },
                icon: Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded),
                label: Text(playing ? 'Pause' : 'Play race'),
              ),
            ]),
            Slider(
              value: gw.toDouble(),
              min: events.first.toDouble(),
              max: math.max(events.first + 1, events.last).toDouble(),
              divisions: math.max(1, events.last - events.first),
              label: 'GW$gw',
              onChanged: (v) {
                _timer?.cancel();
                setState(() => _gw = v.round());
              },
            ),
            AppCard(
              key: const Key('league_race'),
              padding: const EdgeInsets.all(Gap.m),
              child: SizedBox(
                height: order.length * (barH + 6),
                child: LayoutBuilder(builder: (context, box) {
                  return Stack(children: [
                    for (var i = 0; i < order.length; i++)
                      AnimatedPositioned(
                        key: ValueKey(order[i]),
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeInOutCubic,
                        top: i * (barH + 6),
                        left: 0,
                        right: 0,
                        height: barH,
                        child: Row(children: [
                          SizedBox(
                            width: 22,
                            child: Text('${i + 1}', style: const TextStyle(fontWeight: FontWeight.w900)),
                          ),
                          Expanded(
                            child: LayoutBuilder(builder: (context, b2) {
                              final f = ((totalAt(order[i]) - minV) / (maxV - minV)).clamp(0.08, 1.0);
                              final color = order[i] == widget.me
                                  ? c.highlight
                                  : managerPalette[widget.ids.indexOf(order[i]) % managerPalette.length];
                              return Align(
                                alignment: Alignment.centerLeft,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 650),
                                  curve: Curves.easeInOutCubic,
                                  width: b2.maxWidth * f,
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  decoration: BoxDecoration(
                                    color: color,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: c.ink, width: 1.6),
                                  ),
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    names[order[i]] ?? '${order[i]}',
                                    maxLines: 1,
                                    overflow: TextOverflow.clip,
                                    style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12,
                                        color: AppTheme.onColor(color)),
                                  ),
                                ),
                              );
                            }),
                          ),
                          SizedBox(
                            width: 50,
                            child: Text(Fmt.number(totalAt(order[i])),
                                textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w900)),
                          ),
                        ]),
                      ),
                  ]);
                }),
              ),
            ),
            const SizedBox(height: Gap.s),
            Text(
              'Cumulative points after each gameweek for the current top ${math.min(_size, widget.ids.length)}'
              '${widget.me != null && ids.contains(widget.me) ? ' and you' : ''}.',
              style: TextStyle(fontSize: 11.5, color: c.muted),
            ),
          ],
        );
      },
    );
  }
}

class _H2hMatches extends ConsumerStatefulWidget {
  const _H2hMatches({required this.leagueId, required this.me});
  final int leagueId;
  final int? me;

  @override
  ConsumerState<_H2hMatches> createState() => _H2hMatchesState();
}

class _H2hMatchesState extends ConsumerState<_H2hMatches> with AutomaticKeepAliveClientMixin {
  int? _gw;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final b = ref.watch(bootstrapProvider).value?.data;
    final gw = _gw ?? b?.currentGw ?? 1;
    final matches = ref.watch(h2hMatchesProvider((league: widget.leagueId, event: gw, page: 1)));
    final c = AppColors.of(context);
    return Column(children: [
      Padding(
        padding: const EdgeInsets.all(Gap.s),
        child: Row(children: [
          IconButton(
              onPressed: gw > 1 ? () => setState(() => _gw = gw - 1) : null,
              icon: const Icon(Icons.chevron_left_rounded)),
          Expanded(
              child: Text('Gameweek $gw',
                  textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium)),
          IconButton(
              onPressed: gw < 38 ? () => setState(() => _gw = gw + 1) : null,
              icon: const Icon(Icons.chevron_right_rounded)),
        ]),
      ),
      Expanded(
        child: AsyncView(
          value: matches,
          onRetry: () => ref.invalidate(h2hMatchesProvider),
          data: (m) => m.data.matches.isEmpty
              ? const EmptyView(icon: Icons.event_busy_rounded, title: 'No matches this gameweek')
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
                  itemCount: m.data.matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: Gap.s),
                  itemBuilder: (context, i) {
                    final x = m.data.matches[i];
                    final mine = x.entry1 == widget.me || x.entry2 == widget.me;
                    Widget side(String team, String player, int pts, bool win, TextAlign align, int? entry) =>
                        Expanded(
                          child: InkWell(
                            onTap: entry == null ? null : () => context.push('/manager/$entry'),
                            child: Column(
                              crossAxisAlignment:
                                  align == TextAlign.right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                              children: [
                                Text(team,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontWeight: win ? FontWeight.w900 : FontWeight.w600)),
                                Text(player,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 11.5, color: c.muted)),
                              ],
                            ),
                          ),
                        );
                    return AppCard(
                      borderColor: mine ? Theme.of(context).colorScheme.primary : null,
                      padding: const EdgeInsets.all(Gap.m),
                      child: Row(children: [
                        side(x.entry1Name, x.entry1Player, x.entry1Points, x.entry1Points > x.entry2Points,
                            TextAlign.left, x.entry1),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(x.isBye ? 'BYE' : '${x.entry1Points} – ${x.entry2Points}',
                              style: const TextStyle(fontWeight: FontWeight.w900)),
                        ),
                        side(x.entry2Name, x.entry2Player, x.entry2Points, x.entry2Points > x.entry1Points,
                            TextAlign.right, x.entry2),
                      ]),
                    );
                  },
                ),
        ),
      ),
    ]);
  }
}
