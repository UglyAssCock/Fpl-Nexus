import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../domain/player_query.dart';
import '../../ui/theme/app_theme.dart';

/// Search field + quick position chips + filter/sort sheet trigger.
class PlayerFilterBar extends StatefulWidget {
  const PlayerFilterBar({
    super.key,
    required this.bootstrap,
    required this.query,
    required this.onChanged,
    this.lockPosition = false,
  });

  final Bootstrap bootstrap;
  final PlayerQuery query;
  final ValueChanged<PlayerQuery> onChanged;
  final bool lockPosition;

  @override
  State<PlayerFilterBar> createState() => _PlayerFilterBarState();
}

class _PlayerFilterBarState extends State<PlayerFilterBar> {
  late final _search = TextEditingController(text: widget.query.search);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.query;
    final b = widget.bootstrap;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(Gap.page, Gap.s, Gap.page, Gap.s),
        child: Row(children: [
          Expanded(
            child: TextField(
              key: const Key('player_search'),
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search players or clubs',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: q.search.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _search.clear();
                          widget.onChanged(q.copyWith(search: ''));
                        },
                      ),
              ),
              onChanged: (v) => widget.onChanged(q.copyWith(search: v)),
            ),
          ),
          const SizedBox(width: Gap.s),
          Badge(
            isLabelVisible: q.hasFilters,
            smallSize: 9,
            child: IconButton.filledTonal(
              tooltip: 'Filters & sort',
              onPressed: () async {
                final r = await showModalBottomSheet<PlayerQuery>(
                  context: context, useRootNavigator: true,
                  isScrollControlled: true,
                  builder: (_) => FilterSheet(
                      bootstrap: b, query: q, lockPosition: widget.lockPosition),
                );
                if (r != null) widget.onChanged(r);
              },
              icon: const Icon(Icons.tune_rounded),
            ),
          ),
        ]),
      ),
      SizedBox(
        height: 40,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: Gap.page),
          children: [
            if (!widget.lockPosition) ...[
              _chip('All', q.position == null, () => widget.onChanged(q.copyWith(position: () => null))),
              for (final pos in b.positions)
                _chip(pos.short, q.position == pos.id,
                    () => widget.onChanged(q.copyWith(position: () => pos.id))),
              const VerticalDivider(width: Gap.l, indent: 8, endIndent: 8),
            ],
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ActionChip(
                avatar: Icon(q.descending ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, size: 16),
                label: Text(q.sort.label),
                onPressed: () => widget.onChanged(q.copyWith(descending: !q.descending)),
              ),
            ),
            if (q.teamId != null)
              _chip(b.teamShort(q.teamId!), true, () => widget.onChanged(q.copyWith(teamId: () => null)),
                  removable: true),
            if (q.maxPrice != null)
              _chip('≤ ${Fmt.price(q.maxPrice!)}', true,
                  () => widget.onChanged(q.copyWith(maxPrice: () => null)),
                  removable: true),
          ],
        ),
      ),
    ]);
  }

  Widget _chip(String label, bool selected, VoidCallback onTap, {bool removable = false}) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: FilterChip(
          label: Text(label),
          selected: selected,
          showCheckmark: false,
          onSelected: (_) => onTap(),
          deleteIcon: removable ? const Icon(Icons.close_rounded, size: 16) : null,
          onDeleted: removable ? onTap : null,
        ),
      );
}

class FilterSheet extends StatefulWidget {
  const FilterSheet({super.key, required this.bootstrap, required this.query, this.lockPosition = false});
  final Bootstrap bootstrap;
  final PlayerQuery query;
  final bool lockPosition;

  @override
  State<FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<FilterSheet> {
  late PlayerQuery q = widget.query;

  @override
  Widget build(BuildContext context) {
    final b = widget.bootstrap;
    final t = Theme.of(context).textTheme;
    final prices = b.players.map((p) => p.nowCost);
    final minP = prices.isEmpty ? 35 : prices.reduce((a, b) => a < b ? a : b);
    final maxP = prices.isEmpty ? 150 : prices.reduce((a, b) => a > b ? a : b);
    final teams = [...b.teams]..sort((a, c) => a.name.compareTo(c.name));
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.95,
      builder: (context, controller) => ListView(
        controller: controller,
        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
        children: [
          Row(children: [
            Text('Filter & sort', style: t.titleLarge),
            const Spacer(),
            TextButton(
              onPressed: () => setState(() => q = PlayerQuery(
                  search: q.search, position: widget.lockPosition ? q.position : null)),
              child: const Text('Reset'),
            ),
          ]),
          const SizedBox(height: Gap.m),
          Text('Sort by', style: t.titleSmall),
          const SizedBox(height: Gap.s),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final s in PlayerSort.values)
              ChoiceChip(
                label: Text(s.label),
                selected: q.sort == s,
                onSelected: (_) => setState(() => q = q.copyWith(sort: s)),
              ),
          ]),
          const SizedBox(height: Gap.s),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Highest first'),
            value: q.descending,
            onChanged: (v) => setState(() => q = q.copyWith(descending: v)),
          ),
          if (!widget.lockPosition) ...[
            Text('Position', style: t.titleSmall),
            const SizedBox(height: Gap.s),
            Wrap(spacing: 6, children: [
              ChoiceChip(
                  label: const Text('All'),
                  selected: q.position == null,
                  onSelected: (_) => setState(() => q = q.copyWith(position: () => null))),
              for (final p in b.positions)
                ChoiceChip(
                    label: Text(p.plural),
                    selected: q.position == p.id,
                    onSelected: (_) => setState(() => q = q.copyWith(position: () => p.id))),
            ]),
            const SizedBox(height: Gap.l),
          ],
          Text('Club', style: t.titleSmall),
          const SizedBox(height: Gap.s),
          DropdownButtonFormField<int?>(
            initialValue: q.teamId,
            isExpanded: true,
            items: [
              const DropdownMenuItem(value: null, child: Text('All clubs')),
              for (final team in teams) DropdownMenuItem(value: team.id, child: Text(team.name)),
            ],
            onChanged: (v) => setState(() => q = q.copyWith(teamId: () => v)),
          ),
          const SizedBox(height: Gap.l),
          Text('Maximum price: ${q.maxPrice == null ? 'any' : Fmt.price(q.maxPrice!)}', style: t.titleSmall),
          Slider(
            min: minP.toDouble(),
            max: maxP.toDouble(),
            divisions: (maxP - minP).clamp(1, 200),
            value: (q.maxPrice ?? maxP).toDouble().clamp(minP.toDouble(), maxP.toDouble()),
            label: Fmt.price(q.maxPrice ?? maxP),
            onChanged: (v) => setState(() =>
                q = q.copyWith(maxPrice: () => v.round() >= maxP ? null : v.round())),
          ),
          Text('Minimum minutes played: ${q.minMinutes}', style: t.titleSmall),
          Slider(
            min: 0,
            max: 1500,
            divisions: 15,
            value: q.minMinutes.toDouble().clamp(0, 1500),
            label: '${q.minMinutes}',
            onChanged: (v) => setState(() => q = q.copyWith(minMinutes: v.round())),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Available players only'),
            subtitle: const Text('Hide injured, suspended and doubtful players'),
            value: q.availableOnly,
            onChanged: (v) => setState(() => q = q.copyWith(availableOnly: v)),
          ),
          const SizedBox(height: Gap.l),
          FilledButton(
            onPressed: () => Navigator.pop(context, q),
            child: const Text('Apply'),
          ),
        ],
      ),
    );
  }
}
