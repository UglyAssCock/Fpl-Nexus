import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../domain/insights.dart';
import '../../state/data_providers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

Color statusColor(BuildContext context, String status) {
  final c = AppColors.of(context);
  return switch (status) {
    'd' => c.warning,
    'a' => c.success,
    _ => c.danger,
  };
}

String statusLabel(String s) => switch (s) {
      'i' => 'Injured',
      'd' => 'Doubtful',
      's' => 'Suspended',
      'u' => 'Unavailable',
      'n' => 'Not in squad',
      _ => 'Available',
    };

// ================================================================ injuries

/// Injury news: latest updates, and a per-club count with details.
class InjuriesScreen extends ConsumerWidget {
  const InjuriesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Injury news'),
          bottom: const TabBar(tabs: [
            Tab(key: Key('inj_tab_latest'), text: 'Latest'),
            Tab(key: Key('inj_tab_teams'), text: 'By club'),
          ]),
        ),
        body: AsyncView(
          value: boot,
          onRetry: () => ref.invalidate(bootstrapProvider),
          data: (bf) {
            final b = bf.data;
            final flagged = flaggedPlayers(b);
            final byTeam = <int, List<Player>>{};
            for (final p in flagged) {
              byTeam.putIfAbsent(p.teamId, () => []).add(p);
            }
            final teams = b.teams.toList()
              ..sort((a, z) => (byTeam[z.id]?.length ?? 0).compareTo(byTeam[a.id]?.length ?? 0));
            return TabBarView(children: [
              ListView(
                key: const Key('inj_latest'),
                padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
                children: [
                  if (flagged.isEmpty)
                    const EmptyView(icon: Icons.healing_rounded, title: 'No injury news')
                  else
                    AppCard(
                      padding: EdgeInsets.zero,
                      child: Column(children: [for (final p in flagged.take(120)) InjuryTile(bootstrap: b, player: p)]),
                    ),
                ],
              ),
              ListView(
                key: const Key('inj_teams'),
                padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
                children: [
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final t in teams)
                        ListTile(
                          key: Key('inj_team_${t.id}'),
                          leading: TeamBadge(t.shortName, size: 28),
                          title: Text(t.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                          subtitle: Text(_breakdown(byTeam[t.id] ?? const [])),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('${byTeam[t.id]?.length ?? 0}',
                                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 18)),
                            const Icon(Icons.chevron_right_rounded),
                          ]),
                          onTap: () => context.push('/injuries/${t.id}'),
                        ),
                    ]),
                  ),
                ],
              ),
            ]);
          },
        ),
      ),
    );
  }

  static String _breakdown(List<Player> l) {
    if (l.isEmpty) return 'No flagged players';
    final i = l.where((p) => p.status == 'i').length;
    final d = l.where((p) => p.status == 'd').length;
    final o = l.length - i - d;
    return [
      if (i > 0) '$i injured',
      if (d > 0) '$d doubtful',
      if (o > 0) '$o other',
    ].join(' · ');
  }
}

class TeamInjuriesScreen extends ConsumerWidget {
  const TeamInjuriesScreen({super.key, required this.teamId});
  final int teamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final b = boot.value?.data;
    return Scaffold(
      appBar: AppBar(title: Text(b?.team(teamId)?.name ?? 'Club')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (bf) {
          final list = flaggedPlayers(bf.data).where((p) => p.teamId == teamId).toList();
          if (list.isEmpty) {
            return const EmptyView(icon: Icons.health_and_safety_rounded, title: 'Full squad available');
          }
          final c = AppColors.of(context);
          return ListView.separated(
            key: const Key('team_injuries'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: Gap.s),
            itemBuilder: (context, i) {
              final p = list[i];
              final n = InjuryNews.parse(p.news, status: p.status);
              Widget fact(String label, String value) => Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(label.toUpperCase(),
                          style: TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: c.muted)),
                      const SizedBox(height: 2),
                      Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
                    ]),
                  );
              return AppCard(
                key: Key('inj_player_${p.id}'),
                onTap: () => context.push('/player/${p.id}'),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Expanded(
                      child: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                    ),
                    Pill(statusLabel(p.status),
                        dense: true,
                        color: statusColor(context, p.status).withValues(alpha: 0.18),
                        textColor: statusColor(context, p.status)),
                  ]),
                  const SizedBox(height: Gap.s),
                  Row(children: [
                    fact('Type', n.type),
                    fact('Reported', Fmt.date(p.newsAdded)),
                    fact('Expected back', n.expectedBack ?? (p.chanceNextRound != null ? '${p.chanceNextRound}% next GW' : 'Unknown')),
                  ]),
                  const SizedBox(height: Gap.s),
                  Text(p.news, style: TextStyle(fontSize: 12, color: c.muted)),
                ]),
              );
            },
          );
        },
      ),
    );
  }
}

class InjuryTile extends StatelessWidget {
  const InjuryTile({super.key, required this.bootstrap, required this.player});
  final Bootstrap bootstrap;
  final Player player;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final p = player;
    final n = InjuryNews.parse(p.news, status: p.status);
    return ListTile(
      key: Key('inj_${p.id}'),
      onTap: () => context.push('/player/${p.id}'),
      leading: TeamBadge(bootstrap.teamShort(p.teamId), size: 28),
      title: Row(children: [
        Flexible(child: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w800))),
        const SizedBox(width: 6),
        Icon(Icons.circle, size: 9, color: statusColor(context, p.status)),
      ]),
      subtitle: Text(
        '${n.type}${n.expectedBack != null ? ' · back ${n.expectedBack}' : n.chance != null ? ' · ${n.chance}%' : ''}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(p.newsAdded == null ? '' : Fmt.ago(p.newsAdded!),
          style: TextStyle(fontSize: 11, color: c.muted)),
    );
  }
}

// ============================================================ new players

class NewPlayersScreen extends ConsumerWidget {
  const NewPlayersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Newly added players')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (bf) {
          final b = bf.data;
          final list = newlyAddedPlayers(b);
          final c = AppColors.of(context);
          return ListView(
            key: const Key('new_players'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
            children: [
              Text('The latest players added to the game, newest first.',
                  style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: Gap.s),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final p in list)
                    ListTile(
                      key: Key('newp_${p.id}'),
                      dense: true,
                      onTap: () => context.push('/player/${p.id}'),
                      leading: TeamBadge(b.teamShort(p.teamId), size: 26),
                      title: Text(p.webName, style: const TextStyle(fontWeight: FontWeight.w800)),
                      subtitle: Text(
                          '${b.positionShort(p.positionId)} · ${b.team(p.teamId)?.name ?? ''}'
                          '${p.teamJoinDate != null ? ' · joined club ${Fmt.date(p.teamJoinDate)}' : ''}'),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text(Fmt.price(p.nowCost), style: const TextStyle(fontWeight: FontWeight.w900)),
                        Text('${p.selectedByPercent.toStringAsFixed(1)}%', style: TextStyle(fontSize: 11, color: c.muted)),
                      ]),
                    ),
                ]),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ======================================================= most valuable

class MostValuableScreen extends ConsumerWidget {
  const MostValuableScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(sessionProvider).managerId;
    return Scaffold(
      appBar: AppBar(title: const Text('Most valuable teams')),
      body: AsyncView(
        value: ref.watch(mostValuableTeamsProvider),
        onRetry: () => ref.invalidate(mostValuableTeamsProvider),
        data: (d) {
          final c = AppColors.of(context);
          return ListView.builder(
            key: const Key('most_valuable'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
            itemCount: d.data.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Text('Top 100 squads by team value plus money in the bank (official).',
                      style: TextStyle(fontSize: 12, color: c.muted)),
                );
              }
              final t = d.data[i - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                color: t.entry == me ? c.highlight : null,
                child: ListTile(
                  key: Key('mv_${t.entry}'),
                  dense: true,
                  onTap: () => context.push('/manager/${t.entry}'),
                  leading: SizedBox(
                      width: 30, child: Text('$i', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
                  title: Text(t.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${t.playerName} · ${t.totalTransfers} transfers'),
                  trailing: Text(Fmt.price(t.valueWithBank),
                      style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ========================================================= best leagues

class BestLeaguesScreen extends ConsumerWidget {
  const BestLeaguesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Best leagues')),
      body: AsyncView(
        value: ref.watch(bestLeaguesProvider),
        onRetry: () => ref.invalidate(bestLeaguesProvider),
        data: (d) {
          final c = AppColors.of(context);
          return ListView.builder(
            key: const Key('best_leagues'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
            itemCount: d.data.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Text('Top 100 private classic leagues by average manager score (official).',
                      style: TextStyle(fontSize: 12, color: c.muted)),
                );
              }
              final l = d.data[i - 1];
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  key: Key('bl_${l.league}'),
                  dense: true,
                  onTap: () => context.push('/league/${l.league}'),
                  leading: SizedBox(
                      width: 30, child: Text('$i', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15))),
                  title: Text(l.name,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800)),
                  subtitle: Text('${Fmt.number(l.entries)} managers'),
                  trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(l.averageScore.toStringAsFixed(1),
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text('avg', style: TextStyle(fontSize: 10.5, color: c.muted)),
                  ]),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ========================================================== set pieces

class SetPiecesScreen extends ConsumerWidget {
  const SetPiecesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Set-piece takers')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (bf) {
          final b = bf.data;
          final c = AppColors.of(context);
          String takers(int team, int? Function(Player) order) {
            final l = b.players.where((p) => p.teamId == team && order(p) != null).toList()
              ..sort((a, z) => order(a)!.compareTo(order(z)!));
            return l.isEmpty ? '—' : l.take(3).map((p) => p.webName).join(', ');
          }

          final teams = b.teams.toList()..sort((a, z) => a.name.compareTo(z.name));
          return ListView(
            key: const Key('set_pieces'),
            padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
            children: [
              Text('Official FPL pecking order, first choice first.', style: TextStyle(fontSize: 12, color: c.muted)),
              const SizedBox(height: Gap.s),
              for (final t in teams)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: AppCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        TeamBadge(t.shortName, size: 24),
                        const SizedBox(width: Gap.s),
                        Text(t.name, style: const TextStyle(fontWeight: FontWeight.w900)),
                      ]),
                      const SizedBox(height: 6),
                      for (final (label, order) in <(String, int? Function(Player))>[
                        ('Penalties', (p) => p.penaltiesOrder),
                        ('Direct free kicks', (p) => p.directFreekicksOrder),
                        ('Corners & indirect', (p) => p.cornersOrder),
                      ])
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            SizedBox(
                                width: 130,
                                child: Text(label, style: TextStyle(fontSize: 12.5, color: c.muted))),
                            Expanded(
                                child: Text(takers(t.id, order),
                                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5))),
                          ]),
                        ),
                    ]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
