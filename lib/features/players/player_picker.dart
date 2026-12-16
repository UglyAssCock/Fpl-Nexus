import 'package:material_ui/material_ui.dart';

import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/player_query.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/player_tile.dart';
import '../../ui/widgets/states.dart';
import 'player_filters.dart';

/// Full-height searchable player picker used by Compare and Transfers.
Future<Player?> pickPlayer(
  BuildContext context, {
  required Bootstrap bootstrap,
  List<Fixture>? fixtures,
  PlayerQuery initial = const PlayerQuery(),
  bool lockPosition = false,
  Set<int> exclude = const {},
  String title = 'Choose a player',
  String? Function(Player p)? disabledReason,
  String Function(Player p)? trailing,
}) {
  return showModalBottomSheet<Player>(
    context: context, useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => _PickerSheet(
      bootstrap: bootstrap,
      fixtures: fixtures,
      initial: initial,
      lockPosition: lockPosition,
      exclude: exclude,
      title: title,
      disabledReason: disabledReason,
      trailing: trailing,
    ),
  );
}

class _PickerSheet extends StatefulWidget {
  const _PickerSheet({
    required this.bootstrap,
    required this.fixtures,
    required this.initial,
    required this.lockPosition,
    required this.exclude,
    required this.title,
    required this.disabledReason,
    required this.trailing,
  });

  final Bootstrap bootstrap;
  final List<Fixture>? fixtures;
  final PlayerQuery initial;
  final bool lockPosition;
  final Set<int> exclude;
  final String title;
  final String? Function(Player p)? disabledReason;
  final String Function(Player p)? trailing;

  @override
  State<_PickerSheet> createState() => _PickerSheetState();
}

class _PickerSheetState extends State<_PickerSheet> {
  late PlayerQuery _q = widget.initial;

  @override
  Widget build(BuildContext context) {
    final list = _q
        .apply(widget.bootstrap)
        .where((p) => !widget.exclude.contains(p.id))
        .toList();
    final c = AppColors.of(context);
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * 0.9,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          child: Row(children: [
            Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleLarge)),
            IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded)),
          ]),
        ),
        PlayerFilterBar(
          bootstrap: widget.bootstrap,
          query: _q,
          lockPosition: widget.lockPosition,
          onChanged: (q) => setState(() => _q = q),
        ),
        Expanded(
          child: list.isEmpty
              ? const EmptyView(icon: Icons.search_off_rounded, title: 'No players found')
              : ListView.builder(
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final p = list[i];
                    final reason = widget.disabledReason?.call(p);
                    return Opacity(
                      opacity: reason == null ? 1 : 0.45,
                      child: PlayerTile(
                        player: p,
                        bootstrap: widget.bootstrap,
                        fixtures: widget.fixtures,
                        trailing: widget.trailing?.call(p) ?? _q.sort.display(p),
                        trailingLabel: widget.trailing == null ? _q.sort.short : null,
                        subtitleExtra: reason,
                        onTap: () {
                          if (reason != null) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(reason)));
                            return;
                          }
                          Navigator.pop(context, p);
                        },
                      ),
                    );
                  },
                ),
        ),
        Container(height: 1, color: c.cardBorder),
      ]),
    );
  }
}
