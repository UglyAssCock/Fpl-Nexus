import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/history.dart';
import '../../data/models/my_team.dart';
import '../../domain/lineup.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/states.dart';

enum ChipAvailability { available, used, active, expired, upcoming, unknown }

class ChipRow {
  const ChipRow(this.def, this.availability, {this.usedIn, this.official = false});
  final ChipDef def;
  final ChipAvailability availability;
  final int? usedIn;

  /// True when the status came from the authenticated FPL endpoint.
  final bool official;
}

/// Combines chip definitions with the manager's usage. When signed in the
/// official status is used; otherwise it is derived from public history.
List<ChipRow> buildChipRows({
  required Bootstrap bootstrap,
  EntryHistory? history,
  MyTeam? myTeam,
}) {
  final nextGw = bootstrap.nextGw ?? 39;
  return [
    for (final def in bootstrap.chips)
      () {
        final official = myTeam?.chips.where((c) => c.id == def.id || (c.name == def.name && c.startEvent == def.startEvent)).firstOrNull;
        if (official != null) {
          final a = switch (official.status) {
            'available' => ChipAvailability.available,
            'played' => ChipAvailability.used,
            'active' => ChipAvailability.active,
            _ => official.isPending
                ? ChipAvailability.active
                : (nextGw > def.stopEvent ? ChipAvailability.expired : nextGw < def.startEvent ? ChipAvailability.upcoming : ChipAvailability.unknown),
          };
          return ChipRow(def, a,
              usedIn: official.playedBy.isEmpty ? null : official.playedBy.first, official: true);
        }
        final used = history?.chips
            .where((u) => u.name == def.name && u.event >= def.startEvent && u.event <= def.stopEvent)
            .firstOrNull;
        if (used != null) return ChipRow(def, ChipAvailability.used, usedIn: used.event);
        if (nextGw > def.stopEvent) return ChipRow(def, ChipAvailability.expired);
        if (nextGw < def.startEvent) return ChipRow(def, ChipAvailability.upcoming);
        return ChipRow(def, history == null ? ChipAvailability.unknown : ChipAvailability.available);
      }(),
  ];
}

class ChipsScreen extends ConsumerWidget {
  const ChipsScreen({super.key});

  static String describe(String chip) => switch (chip) {
        'wildcard' => 'Unlimited free transfers for one gameweek. Changes are permanent.',
        'freehit' => 'Unlimited free transfers for one gameweek; your squad returns to its previous state afterwards.',
        'bboost' => 'Points scored by your four substitutes are added to your total for one gameweek.',
        '3xc' => 'Your captain’s points are tripled instead of doubled for one gameweek.',
        _ => 'Special chip for this season.',
      };

  static IconData icon(String chip) => switch (chip) {
        'wildcard' => Icons.style_rounded,
        'freehit' => Icons.flash_on_rounded,
        'bboost' => Icons.event_seat_rounded,
        '3xc' => Icons.looks_3_rounded,
        _ => Icons.bolt_rounded,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final session = ref.watch(sessionProvider);
    final history = ref.watch(myHistoryProvider).value?.data;
    final myTeam = ref.watch(myTeamProvider).value?.data;
    final c = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Chips')),
      body: AsyncView(
        value: boot,
        onRetry: () => ref.invalidate(bootstrapProvider),
        data: (b) {
          final rows = buildChipRows(bootstrap: b.data, history: history, myTeam: myTeam);
          if (rows.isEmpty) {
            return const EmptyView(icon: Icons.bolt_rounded, title: 'No chips this season');
          }
          final halves = <String, List<ChipRow>>{};
          for (final r in rows) {
            halves
                .putIfAbsent('Gameweeks ${r.def.startEvent <= 2 ? 1 : r.def.startEvent}–${r.def.stopEvent}', () => [])
                .add(r);
          }
          return RefreshIndicator(
            onRefresh: () => Refresh.home(ref),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xxl),
              children: [
                AppCard(
                  padding: const EdgeInsets.all(Gap.m),
                  child: Row(children: [
                    Icon(session.signedIn ? Icons.verified_user_rounded : Icons.info_outline_rounded,
                        color: session.signedIn ? c.success : c.muted),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: Text(
                        session.signedIn
                            ? 'Chip status comes directly from your FPL account.'
                            : session.hasManager
                                ? 'Status is worked out from your public chip history. Sign in to play chips.'
                                : 'Connect your team to see which chips you still have.',
                        style: TextStyle(fontSize: 12.5, color: c.muted),
                      ),
                    ),
                  ]),
                ),
                for (final h in halves.entries) ...[
                  SectionHeader(h.key),
                  for (final r in h.value)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Gap.m),
                      child: _ChipCard(row: r, bootstrap: b.data, myTeam: myTeam),
                    ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ChipCard extends ConsumerStatefulWidget {
  const _ChipCard({required this.row, required this.bootstrap, required this.myTeam});
  final ChipRow row;
  final Bootstrap bootstrap;
  final MyTeam? myTeam;

  @override
  ConsumerState<_ChipCard> createState() => _ChipCardState();
}

class _ChipCardState extends ConsumerState<_ChipCard> {
  bool _busy = false;

  Future<void> _activate() async {
    final r = widget.row;
    final name = r.def.name;
    final gw = widget.bootstrap.nextEvent;
    if (name == 'wildcard' || name == 'freehit') {
      // Transfer chips are played together with transfers.
      context.push('/transfers');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Choose “Play ${Fmt.chipName(name)}” in the transfer summary to confirm.')));
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(ChipsScreen.icon(name)),
        title: Text('Play ${Fmt.chipName(name)}?'),
        content: Text(
            '${ChipsScreen.describe(name)}\n\nIt will be active for ${gw?.name ?? 'the next gameweek'}. '
            'You can only play one chip per gameweek.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Play chip')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final entry = ref.read(sessionProvider).managerId;
    final team = widget.myTeam;
    if (entry == null || team == null) return;
    setState(() => _busy = true);
    try {
      final picks = LineupEditor(widget.bootstrap).normalise(team.picks);
      await ref.read(repositoryProvider).saveTeam(entryId: entry, picks: picks, chip: name);
      await Refresh.squad(ref);
      final updated = await ref.read(myTeamProvider.future);
      final active = updated?.data.chips.any((c) => c.name == name && c.isActive) ?? false;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(active
            ? '${Fmt.chipName(name)} is active — confirmed by FPL.'
            : 'FPL accepted the request. Pull to refresh to confirm the chip status.'),
      ));
    } catch (e) {
      if (!mounted) return;
      final err = ApiException.from(e);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Chip not played'),
          content: Text(err.details ?? err.message),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.row;
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final signedIn = ref.watch(sessionProvider).signedIn;
    final (label, color) = switch (r.availability) {
      ChipAvailability.available => ('Available', c.success),
      ChipAvailability.used => ('Played${r.usedIn == null ? '' : ' · GW${r.usedIn}'}', c.muted),
      ChipAvailability.active => ('Active', scheme.primary),
      ChipAvailability.expired => ('Expired', c.muted),
      ChipAvailability.upcoming => ('From GW${r.def.startEvent}', c.warning),
      ChipAvailability.unknown => ('Unknown', c.muted),
    };
    final canPlay = signedIn && r.availability == ChipAvailability.available && r.official;
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(ChipsScreen.icon(r.def.name), color: scheme.primary),
          ),
          const SizedBox(width: Gap.m),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(Fmt.chipName(r.def.name), style: Theme.of(context).textTheme.titleMedium),
              Text('GW${r.def.startEvent}–${r.def.stopEvent}', style: TextStyle(color: c.muted, fontSize: 12)),
            ]),
          ),
          Pill(label, color: color.withValues(alpha: 0.14), textColor: color),
          if (!r.official && r.availability != ChipAvailability.unknown) ...[
            const SizedBox(width: 4),
            const CalcMark(),
          ],
        ]),
        const SizedBox(height: Gap.m),
        Text(ChipsScreen.describe(r.def.name), style: TextStyle(color: c.muted, fontSize: 13)),
        if (canPlay) ...[
          const SizedBox(height: Gap.m),
          SizedBox(
            width: double.infinity,
            child: FilledButton.tonal(
              onPressed: _busy ? null : _activate,
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text('Play ${Fmt.chipName(r.def.name)}'),
            ),
          ),
        ],
      ]),
    );
  }
}
