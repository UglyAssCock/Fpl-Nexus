import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/entry.dart';
import '../../state/data_providers.dart';
import '../../state/favourites.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';
import 'cups.dart';

/// Extracts a league ID from a number or a pasted FPL league URL.
int? parseLeagueInput(String input) {
  final t = input.trim();
  final direct = int.tryParse(t);
  if (direct != null) return direct > 0 ? direct : null;
  final m = RegExp(r'leagues/(\d+)').firstMatch(t);
  return m == null ? null : int.tryParse(m.group(1)!);
}

class LeaguesScreen extends ConsumerStatefulWidget {
  const LeaguesScreen({super.key});

  @override
  ConsumerState<LeaguesScreen> createState() => _LeaguesScreenState();
}

class _LeaguesScreenState extends ConsumerState<LeaguesScreen> {
  String _filter = '';

  Future<void> _openById() async {
    final controller = TextEditingController();
    var h2h = false;
    final result = await showDialog<(int, bool)>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Find a league'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Enter a league ID or paste a league link from the FPL website. FPL does not offer a public search by name.'),
            const SizedBox(height: Gap.m),
            TextField(
              controller: controller,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'e.g. 314'),
            ),
            const SizedBox(height: Gap.s),
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Classic')),
                ButtonSegment(value: true, label: Text('Head-to-head')),
              ],
              selected: {h2h},
              onSelectionChanged: (v) => setState(() => h2h = v.first),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final id = parseLeagueInput(controller.text);
                if (id == null) return;
                Navigator.pop(ctx, (id, h2h));
              },
              child: const Text('Open'),
            ),
          ],
        ),
      ),
    );
    if (result != null && mounted) {
      context.push('/league/${result.$1}${result.$2 ? '?type=h2h' : ''}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final entry = ref.watch(myEntryProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Leagues'),
          actions: [
            IconButton(
              tooltip: 'Open league by ID',
              onPressed: _openById,
              icon: const Icon(Icons.travel_explore_rounded),
            ),
          ],
          bottom: const TabBar(tabs: [
            Tab(key: Key('tab_leagues'), text: 'Leagues'),
            Tab(key: Key('tab_cups'), text: 'Cups'),
          ]),
        ),
        body: !session.hasManager
            ? EmptyView(
                icon: Icons.emoji_events_rounded,
                title: 'Connect to see your leagues',
                message:
                    'Your classic and head-to-head leagues and cups appear here once your Manager ID is linked. You can still open any league by its ID.',
                action: 'Connect',
                onAction: () => context.push('/connect'),
              )
            : AsyncView(
                value: entry,
                onRetry: () => ref.invalidate(myEntryProvider),
                data: (e) {
                  if (e == null) return const SizedBox.shrink();
                  return TabBarView(children: [
                    _leaguesTab(e.data, e.offline, e.fetchedAt),
                    CupsTab(entry: e.data),
                  ]);
                },
              ),
      ),
    );
  }

  Widget _leaguesTab(Entry e, bool offline, DateTime fetchedAt) {
    bool match(EntryLeague l) =>
        _filter.isEmpty || l.name.toLowerCase().contains(_filter.toLowerCase());
    final favs = ref.watch(favouritesProvider);
    bool fav(EntryLeague l) => favs.any((f) =>
        f.id == l.id && f.kind == (l.isH2h ? FavouriteKind.h2h : FavouriteKind.classic));
    final all = [...e.classicLeagues, ...e.h2hLeagues];
    final pinned = all.where((l) => fav(l) && match(l)).toList();
    // Favourites that are not (or no longer) in the manager's own list.
    final foreign = favs
        .where((f) => f.kind != FavouriteKind.cup && !all.any((l) => l.id == f.id))
        .where((f) => _filter.isEmpty || f.name.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
    final invitational =
        e.classicLeagues.where((l) => l.isPrivate && match(l) && !fav(l)).toList();
    final general = e.classicLeagues.where((l) => !l.isPrivate && match(l) && !fav(l)).toList();
    final h2h = e.h2hLeagues.where((l) => match(l) && !fav(l)).toList();
    return RefreshIndicator(
      onRefresh: () => Refresh.home(ref),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
        children: [
          TextField(
            decoration: const InputDecoration(
              hintText: 'Search your leagues',
              prefixIcon: Icon(Icons.search_rounded),
            ),
            onChanged: (v) => setState(() => _filter = v),
          ),
          if (offline) ...[
            const SizedBox(height: Gap.m),
            OfflineBanner(fetchedAt: fetchedAt),
          ],
          if (pinned.isNotEmpty || foreign.isNotEmpty) ...[
            const SectionHeader('Favourites', subtitle: 'Tap the star on any league or cup to pin it'),
            if (pinned.isNotEmpty) _LeagueList(leagues: pinned, keyPrefix: 'fav'),
            if (foreign.isNotEmpty) ...[
              if (pinned.isNotEmpty) const SizedBox(height: Gap.s),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final f in foreign)
                    ListTile(
                      title: Text(f.name.isEmpty ? 'League ${f.id}' : f.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text('ID ${f.id}'),
                      onTap: () => context.push(f.route),
                      trailing: FavouriteButton(f),
                    ),
                ]),
              ),
            ],
          ],
          if (invitational.isNotEmpty) ...[
            const SectionHeader('Invitational classic leagues',
                subtitle: 'Friends, family and private leagues'),
            _LeagueList(leagues: invitational),
          ],
          if (h2h.isNotEmpty) ...[
            const SectionHeader('Head-to-head leagues'),
            _LeagueList(leagues: h2h),
          ],
          if (general.isNotEmpty) ...[
            const SectionHeader('General leagues',
                subtitle: 'Overall, country, club and gameweek leagues'),
            _LeagueList(leagues: general),
          ],
          if (pinned.isEmpty && invitational.isEmpty && h2h.isEmpty && general.isEmpty && foreign.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: Gap.xl),
              child: EmptyView(icon: Icons.search_off_rounded, title: 'No leagues match'),
            ),
        ],
      ),
    );
  }
}

class _LeagueList extends StatelessWidget {
  const _LeagueList({required this.leagues, this.keyPrefix = 'league'});
  final List<EntryLeague> leagues;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(children: [
        for (var i = 0; i < leagues.length; i++) ...[
          if (i > 0) const Divider(indent: Gap.l, endIndent: Gap.l),
          ListTile(
            key: Key('${keyPrefix}_${leagues[i].id}'),
            contentPadding: const EdgeInsets.only(left: Gap.l, right: Gap.xs),
            onTap: () => context.push('/league/${leagues[i].id}${leagues[i].isH2h ? '?type=h2h' : ''}'),
            onLongPress: () {
              Clipboard.setData(ClipboardData(text: '${leagues[i].id}'));
              ScaffoldMessenger.of(context)
                  .showSnackBar(const SnackBar(content: Text('League ID copied')));
            },
            title: Text(leagues[i].name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
              leagues[i].rankCount == null
                  ? 'ID ${leagues[i].id}'
                  : '${Fmt.compact(leagues[i].rankCount)} managers · top ${leagues[i].percentileRank ?? '—'}%',
              style: TextStyle(color: c.muted, fontSize: 12),
            ),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if (leagues[i].rankChange != null) RankChange(leagues[i].rankChange!),
              Text(Fmt.rank(leagues[i].entryRank),
                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
              FavouriteButton(Favourite(
                  leagues[i].isH2h ? FavouriteKind.h2h : FavouriteKind.classic,
                  leagues[i].id,
                  leagues[i].name)),
            ]),
          ),
        ],
      ]),
    );
  }
}
