import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_widgets.dart';
import '../../core/utils/format.dart';
import '../../domain/player_query.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/player_tile.dart';
import '../../ui/widgets/states.dart';
import 'player_filters.dart';

class PlayersScreen extends ConsumerStatefulWidget {
  const PlayersScreen({super.key});

  @override
  ConsumerState<PlayersScreen> createState() => _PlayersScreenState();
}

class _PlayersScreenState extends ConsumerState<PlayersScreen> {
  PlayerQuery _q = const PlayerQuery();
  final Set<int> _compare = {};

  @override
  Widget build(BuildContext context) {
    final boot = ref.watch(bootstrapProvider);
    final fixtures = ref.watch(fixturesProvider).value?.data;
    final c = AppColors.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Players'),
        actions: [
          IconButton(
            tooltip: 'Statistics',
            onPressed: () => context.push('/stats'),
            icon: const Icon(Icons.insights_rounded),
          ),
        ],
      ),
      floatingActionButton: _compare.length >= 2
          ? FloatingActionButton.extended(
              onPressed: () => context.push('/compare?ids=${_compare.join(',')}'),
              icon: const Icon(Icons.compare_arrows_rounded),
              label: Text('Compare ${_compare.length}'),
            )
          : null,
      bottomNavigationBar: const AdaptiveBanner(),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) {
          final list = _q.apply(b.data);
          return Column(children: [
            PlayerFilterBar(
              bootstrap: b.data,
              query: _q,
              onChanged: (q) => setState(() => _q = q),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.xs),
              child: Row(children: [
                Text('${list.length} players',
                    style: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
                const SizedBox(width: Gap.s),
                const Spacer(),
                if (b.offline)
                  FreshnessBadge(fetchedAt: b.fetchedAt, offline: true)
                else
                  Flexible(
                    flex: 6,
                    child: Text('Long-press to compare',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.end,
                        style: TextStyle(color: c.muted, fontSize: 12)),
                  ),
              ]),
            ),
            Expanded(
              child: list.isEmpty
                  ? const EmptyView(
                      icon: Icons.person_search_rounded,
                      title: 'No players match',
                      message: 'Try a different search or clear some filters.')
                  : RefreshIndicator(
                      onRefresh: () => Refresh.core(ref),
                      child: ListView.separated(
                        padding: const EdgeInsets.only(bottom: 96),
                        itemCount: list.length,
                        separatorBuilder: (_, _) => const Divider(indent: Gap.page, endIndent: Gap.page),
                        itemBuilder: (context, i) {
                          final p = list[i];
                          final selected = _compare.contains(p.id);
                          return GestureDetector(
                            onLongPress: () => setState(() {
                              selected ? _compare.remove(p.id) : _compare.add(p.id);
                            }),
                            child: PlayerTile(
                              key: ValueKey(p.id),
                              player: p,
                              bootstrap: b.data,
                              fixtures: fixtures,
                              selected: selected,
                              trailing: _q.sort.display(p),
                              trailingLabel: _q.sort.short,
                              subtitleExtra: _q.sort == PlayerSort.selected
                                  ? '${p.totalPoints} pts'
                                  : '${Fmt.pct(p.selectedByPercent)} sel',
                              onTap: _compare.isNotEmpty
                                  ? () => setState(() {
                                        selected ? _compare.remove(p.id) : _compare.add(p.id);
                                      })
                                  : () => context.push('/player/${p.id}'),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ]);
        },
      ),
    );
  }
}
