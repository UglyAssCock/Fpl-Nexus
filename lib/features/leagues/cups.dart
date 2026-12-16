import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/entry.dart';
import '../../data/models/league.dart';
import '../../state/data_providers.dart';
import '../../state/favourites.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

/// Human-friendly cup round name. FPL names early rounds of huge cups
/// "Round of 16777216" etc.; those read better as plain gameweek rounds.
String cupRoundName(H2hMatch m) {
  final n = m.knockoutName.trim();
  final big = RegExp(r'Round of (\d+)').firstMatch(n);
  if (n.isEmpty || (big != null && int.parse(big.group(1)!) > 64)) return 'GW${m.event} round';
  return n;
}

/// "Cups" tab: the overall FPL Cup plus every league cup the manager is in.
class CupsTab extends ConsumerWidget {
  const CupsTab({super.key, required this.entry});
  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = AppColors.of(context);
    final favs = ref.watch(favouritesProvider).where((f) => f.kind == FavouriteKind.cup).toList();
    final fplCup = entry.cupMatches.toList()..sort((a, b) => b.event.compareTo(a.event));
    final fplCupLeague = fplCup.firstOrNull?.league;
    // The overall league's cup is the FPL Cup itself: list it once.
    final running = entry.classicLeagues
        .where((l) => l.cupLeague != null && l.cupLeague != fplCupLeague)
        .toList();
    final pending = entry.classicLeagues.where((l) => l.hasCup && l.cupLeague == null).toList();

    return ListView(
      key: const Key('cups_list'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        if (favs.isNotEmpty) ...[
          const SectionHeader('Favourite cups'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final f in favs)
                ListTile(
                  leading: const Icon(Icons.emoji_events_rounded),
                  title: Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => context.push(f.route),
                  trailing: FavouriteButton(f),
                ),
            ]),
          ),
        ],
        const SectionHeader('FPL Cup', subtitle: 'The official knockout cup for every manager'),
        if (fplCup.isEmpty)
          AppCard(
            child: Text(
              entry.cupStatus.isEmpty
                  ? 'No FPL Cup matches yet. The cup starts later in the season; qualification is based on your gameweek score.'
                  : 'Cup status: ${entry.cupStatus.replaceAll('_', ' ')}',
              style: TextStyle(color: c.muted),
            ),
          )
        else ...[
          for (final m in fplCup.take(3)) ...[
            CupMatchCard(match: m, me: entry.id),
            const SizedBox(height: Gap.s),
          ],
          if (fplCupLeague != null)
            TextButton.icon(
              onPressed: () => context.push('/cup/$fplCupLeague?name=${Uri.encodeComponent('FPL Cup')}'),
              icon: const Icon(Icons.list_rounded),
              label: const Text('All FPL Cup rounds'),
            ),
        ],
        const SectionHeader('League cups', subtitle: 'Cups attached to your classic leagues'),
        if (running.isEmpty)
          AppCard(
            child: Text('None of your leagues has a cup in progress right now.',
                style: TextStyle(color: c.muted)),
          )
        else
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(children: [
              for (final l in running)
                ListTile(
                  key: Key('cup_${l.cupLeague}'),
                  contentPadding: const EdgeInsets.only(left: Gap.l, right: Gap.xs),
                  leading: const Icon(Icons.emoji_events_outlined),
                  title: Text('${l.name} Cup',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text(l.cupQualified == false ? 'Not qualified' : 'Tap for your matches',
                      style: TextStyle(color: c.muted, fontSize: 12)),
                  onTap: () => context.push('/cup/${l.cupLeague}?name=${Uri.encodeComponent('${l.name} Cup')}'),
                  trailing: FavouriteButton(Favourite(FavouriteKind.cup, l.cupLeague!, '${l.name} Cup')),
                ),
            ]),
          ),
        if (pending.isNotEmpty) ...[
          const SectionHeader('Cups starting later'),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final l in pending.take(20)) Pill(l.name, dense: true),
          ]),
        ],
      ],
    );
  }
}

/// One cup tie: the two managers, scores, winner and a compare shortcut.
class CupMatchCard extends StatelessWidget {
  const CupMatchCard({super.key, required this.match, required this.me});
  final H2hMatch match;
  final int? me;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final m = match;
    final mine = me != null && m.involves(me!);
    final opp = me == null ? null : m.opponentOf(me!);
    final decided = m.winner != null;
    Widget side(int? id, String team, String player, int pts, CrossAxisAlignment a) {
      final won = decided && m.winner == id;
      return Expanded(
        child: InkWell(
          onTap: id == null ? null : () => context.push('/manager/$id'),
          child: Column(crossAxisAlignment: a, children: [
            Text(team,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: won ? FontWeight.w900 : FontWeight.w600)),
            Text(player,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: c.muted)),
            if (won)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: FittedBox(fit: BoxFit.scaleDown, child: Pill('WINNER', dense: true)),
              ),
          ]),
        ),
      );
    }

    return AppCard(
      key: Key('cupmatch_${m.id}'),
      borderColor: mine ? Theme.of(context).colorScheme.primary : null,
      padding: const EdgeInsets.all(Gap.m),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Text(cupRoundName(m).toUpperCase(),
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900, color: c.muted, letterSpacing: 0.4)),
          const Spacer(),
          Text('GW${m.event}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted)),
        ]),
        const SizedBox(height: Gap.s),
        Row(children: [
          side(m.entry1, m.entry1Name, m.entry1Player, m.entry1Points, CrossAxisAlignment.start),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: c.highlight,
              border: Border.all(color: c.ink, width: 1.6),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(m.isBye ? 'BYE' : '${m.entry1Points} – ${m.entry2Points}',
                style: TextStyle(fontWeight: FontWeight.w900, color: c.onHighlight)),
          ),
          side(m.entry2, m.entry2Name, m.entry2Player, m.entry2Points, CrossAxisAlignment.end),
        ]),
        if (m.tiebreak != null && m.tiebreak!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('Decided on tiebreak: ${m.tiebreak}',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: c.muted)),
          ),
        if (mine && opp != null && !m.isBye)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              key: Key('cup_compare_${m.id}'),
              onPressed: () => context.push('/managers/compare?ids=$me,$opp&gw=${m.event}'),
              icon: const Icon(Icons.compare_arrows_rounded, size: 18),
              label: const Text('Compare vs opponent'),
            ),
          ),
      ]),
    );
  }
}

/// All of the manager's ties in one cup.
class CupScreen extends ConsumerWidget {
  const CupScreen({super.key, required this.cupId, this.name = 'Cup'});
  final int cupId;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).managerId;
    return Scaffold(
      appBar: AppBar(
        title: Text(name),
        actions: [FavouriteButton(Favourite(FavouriteKind.cup, cupId, name))],
      ),
      body: me == null
          ? EmptyView(
              icon: Icons.emoji_events_rounded,
              title: 'Connect to see your cup ties',
              action: 'Connect',
              onAction: () => context.push('/connect'),
            )
          : AsyncView(
              value: ref.watch(cupMatchesProvider((cup: cupId, entry: me))),
              onRetry: () => ref.invalidate(cupMatchesProvider((cup: cupId, entry: me))),
              data: (p) {
                final ms = p.data.matches.toList()..sort((a, b) => b.event.compareTo(a.event));
                if (ms.isEmpty) {
                  return const EmptyView(
                      icon: Icons.event_busy_rounded,
                      title: 'No ties yet',
                      message: 'Your cup matches appear here once the draw is made.');
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
                  itemCount: ms.length + (p.offline ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: Gap.s),
                  itemBuilder: (context, i) {
                    if (p.offline && i == 0) return OfflineBanner(fetchedAt: p.fetchedAt);
                    return CupMatchCard(match: ms[i - (p.offline ? 1 : 0)], me: me);
                  },
                );
              },
            ),
    );
  }
}
