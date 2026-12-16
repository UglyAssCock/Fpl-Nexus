import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/league.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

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
  int _page = 0;
  bool _hasNext = true;
  bool _loading = false;
  Object? _error;
  DateTime? _fetchedAt;
  bool _offline = false;
  String _filter = '';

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
          : await repo.classicStandings(widget.leagueId, page: next, force: reset);
      setState(() {
        _league = res.data.league;
        _rows.addAll(res.data.rows);
        _page = next;
        _hasNext = res.data.hasNext;
        _fetchedAt = res.fetchedAt;
        _offline = res.offline;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(sessionProvider).managerId;
    final title = _league?.name ?? 'League';
    final standings = _buildStandings(me);
    if (!widget.h2h) {
      return Scaffold(appBar: AppBar(title: Text(title)), body: standings);
    }
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          bottom: const TabBar(tabs: [Tab(text: 'Standings'), Tab(text: 'Matches')]),
        ),
        body: TabBarView(children: [
          standings,
          _H2hMatches(leagueId: widget.leagueId, me: me),
        ]),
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
    if (_rows.isEmpty) {
      return const EmptyView(
          icon: Icons.group_off_rounded,
          title: 'No standings yet',
          message: 'Standings appear after the first gameweek this league scores.');
    }
    final c = AppColors.of(context);
    final rows = _filter.isEmpty
        ? _rows
        : _rows
            .where((r) =>
                r.entryName.toLowerCase().contains(_filter.toLowerCase()) ||
                r.playerName.toLowerCase().contains(_filter.toLowerCase()))
            .toList();
    return RefreshIndicator(
      onRefresh: () => _loadMore(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 400 && _filter.isEmpty) _loadMore();
          return false;
        },
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xxl),
          itemCount: rows.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return Column(children: [
                if (_offline && _fetchedAt != null) OfflineBanner(fetchedAt: _fetchedAt!),
                TextField(
                  decoration: const InputDecoration(
                      hintText: 'Search loaded managers', prefixIcon: Icon(Icons.search_rounded)),
                  onChanged: (v) => setState(() => _filter = v),
                ),
                const SizedBox(height: Gap.m),
                Row(children: [
                  SizedBox(width: 52, child: Text('RANK', style: _head(c))),
                  Expanded(child: Text('MANAGER', style: _head(c))),
                  SizedBox(width: 44, child: Text(widget.h2h ? 'W-D-L' : 'GW', textAlign: TextAlign.right, style: _head(c))),
                  SizedBox(width: 56, child: Text(widget.h2h ? 'PTS' : 'TOTAL', textAlign: TextAlign.right, style: _head(c))),
                ]),
                const SizedBox(height: Gap.xs),
              ]);
            }
            if (i == rows.length + 1) {
              if (_error != null) {
                return ErrorView(error: _error!, compact: true, onRetry: _loadMore);
              }
              if (_loading) {
                return const Padding(
                  padding: EdgeInsets.all(Gap.l),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              return _hasNext && _filter.isEmpty
                  ? TextButton(onPressed: _loadMore, child: const Text('Load more'))
                  : const SizedBox(height: Gap.l);
            }
            final r = rows[i - 1];
            final mine = r.entry == me;
            return Material(
              color: mine ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.1) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => context.push('/manager/${r.entry}'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                  child: Row(children: [
                    SizedBox(
                      width: 52,
                      child: Row(children: [
                        Flexible(
                          child: Text(Fmt.rank(r.rank),
                              maxLines: 1,
                              style: const TextStyle(fontWeight: FontWeight.w800)),
                        ),
                        RankChange(r.rankChange, size: 12),
                      ]),
                    ),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(r.entryName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(r.playerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, color: c.muted)),
                      ]),
                    ),
                    SizedBox(
                      width: 44,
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
                      child: Text(Fmt.number(r.total),
                          textAlign: TextAlign.right,
                          style: const TextStyle(fontWeight: FontWeight.w900)),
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
