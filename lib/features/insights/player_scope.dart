import 'package:material_ui/material_ui.dart';

import '../../data/models/bootstrap.dart';
import '../../ui/theme/app_theme.dart';

/// Filter shared by the insight screens: all players or my team, a position
/// and a club.
@immutable
class PlayerScope {
  const PlayerScope({this.myTeam = false, this.position = 0, this.team = 0});
  final bool myTeam;
  final int position;
  final int team;

  bool matches(Player p, Set<int> myIds) =>
      (!myTeam || myIds.contains(p.id)) &&
      (position == 0 || p.positionId == position) &&
      (team == 0 || p.teamId == team);

  PlayerScope copyWith({bool? myTeam, int? position, int? team}) => PlayerScope(
      myTeam: myTeam ?? this.myTeam, position: position ?? this.position, team: team ?? this.team);
}

class PlayerScopeBar extends StatelessWidget {
  const PlayerScopeBar({
    super.key,
    required this.bootstrap,
    required this.scope,
    required this.onChanged,
    required this.hasMyTeam,
  });
  final Bootstrap bootstrap;
  final PlayerScope scope;
  final ValueChanged<PlayerScope> onChanged;
  final bool hasMyTeam;

  @override
  Widget build(BuildContext context) {
    final teams = bootstrap.teams.toList()..sort((a, b) => a.name.compareTo(b.name));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SingleChildScrollView(
        key: const Key('scope_bar'),
        scrollDirection: Axis.horizontal,
        child: Row(children: [
          ChoiceChip(
            key: const Key('scope_all'),
            label: const Text('All players'),
            selected: !scope.myTeam,
            onSelected: (_) => onChanged(scope.copyWith(myTeam: false)),
          ),
          const SizedBox(width: 6),
          ChoiceChip(
            key: const Key('scope_mine'),
            label: const Text('My team'),
            selected: scope.myTeam,
            onSelected: hasMyTeam ? (_) => onChanged(scope.copyWith(myTeam: true)) : null,
          ),
          const SizedBox(width: Gap.m),
          for (final pos in [0, ...bootstrap.positions.map((p) => p.id)]) ...[
            ChoiceChip(
              key: Key('scope_pos_$pos'),
              label: Text(pos == 0 ? 'Any' : bootstrap.positionShort(pos)),
              selected: scope.position == pos,
              onSelected: (_) => onChanged(scope.copyWith(position: pos)),
            ),
            const SizedBox(width: 6),
          ],
        ]),
      ),
      const SizedBox(height: 6),
      DropdownButtonFormField<int>(
        key: const Key('scope_team'),
        initialValue: scope.team,
        isDense: true,
        isExpanded: true,
        decoration: const InputDecoration(prefixIcon: Icon(Icons.shield_outlined), isDense: true),
        items: [
          const DropdownMenuItem(value: 0, child: Text('All clubs')),
          for (final t in teams) DropdownMenuItem(value: t.id, child: Text(t.name)),
        ],
        onChanged: (v) => onChanged(scope.copyWith(team: v ?? 0)),
      ),
    ]);
  }
}
