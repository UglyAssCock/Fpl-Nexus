import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_widgets.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/my_team.dart';
import '../../domain/player_query.dart';
import '../../domain/transfer_planner.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/player_tile.dart';
import '../../ui/widgets/states.dart';
import '../players/player_picker.dart';

/// Transfer planner and submission. Wrapped in [ProtectedFlow]: never
/// interrupted by full-screen ads.
class TransfersScreen extends ConsumerWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return ProtectedFlow(
      child: Scaffold(
        appBar: AppBar(title: const Text('Transfers')),
        body: !session.hasManager
            ? EmptyView(
                icon: Icons.swap_horiz_rounded,
                title: 'No team connected',
                message: 'Connect your team to plan transfers. Sign in with your Premier League account to confirm them.',
                action: 'Connect',
                onAction: () => context.push('/connect'),
              )
            : const _Loader(),
      ),
    );
  }
}

class _Loader extends ConsumerWidget {
  const _Loader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final boot = ref.watch(bootstrapProvider);
    final squad = ref.watch(mySquadProvider);
    final entry = ref.watch(myEntryProvider);
    final fixtures = ref.watch(fixturesProvider).value?.data ?? const <Fixture>[];
    return AsyncView(
      value: boot,
      onRetry: () => ref.invalidate(bootstrapProvider),
      data: (b) => AsyncView(
        value: squad,
        onRetry: () => Refresh.squad(ref),
        data: (s) {
          if (s == null || s.picks.isEmpty) {
            return const EmptyView(
                icon: Icons.hourglass_empty_rounded,
                title: 'No squad available',
                message: 'Your squad will be available after the first deadline.');
          }
          if (b.data.nextEvent == null) {
            return const EmptyView(
                icon: Icons.flag_rounded,
                title: 'No upcoming deadline',
                message: 'Transfers reopen when the next gameweek is scheduled.');
          }
          return _Planner(
            key: ValueKey(s.fetchedAt),
            bootstrap: b.data,
            squadIds: s.picks.map((p) => p.element).toList(),
            myTeam: s.myTeam,
            publicBank: entry.value?.data.bank ?? 0,
            fixtures: fixtures,
          );
        },
      ),
    );
  }
}

class _Planner extends ConsumerStatefulWidget {
  const _Planner({
    super.key,
    required this.bootstrap,
    required this.squadIds,
    required this.myTeam,
    required this.publicBank,
    required this.fixtures,
  });

  final Bootstrap bootstrap;
  final List<int> squadIds;
  final MyTeam? myTeam;
  final int publicBank;
  final List<Fixture> fixtures;

  @override
  ConsumerState<_Planner> createState() => _PlannerState();
}

class _PlannerState extends ConsumerState<_Planner> {
  final List<PlannedTransfer> _plan = [];
  int _assumedFree = 1;
  String? _chip;
  bool _submitting = false;

  bool get _official => widget.myTeam != null;

  ChipStatus? _chipStatus(String name) =>
      widget.myTeam?.chips.where((c) => c.name == name && c.isAvailable).firstOrNull;

  TransferPlanner get _planner {
    final mt = widget.myTeam;
    final unlimited = (mt?.transfers.unlimited ?? false) || _chip == 'wildcard' || _chip == 'freehit';
    return TransferPlanner(
      bootstrap: widget.bootstrap,
      squad: widget.squadIds,
      sellingPrices: mt?.sellingPrices ?? const {},
      bank: mt?.transfers.bank ?? widget.publicBank,
      freeTransfers: mt?.transfers.freeRemaining ?? _assumedFree,
      unlimited: unlimited,
      costPerTransfer: mt?.transfers.cost ?? 4,
    );
  }

  List<int> get _currentSquad => _planner.preview(_plan).resultingSquad;

  Future<void> _replace(int outId) async {
    final planner = _planner;
    final out = widget.bootstrap.player(outId);
    if (out == null) return;
    final existing = _plan.where((t) => t.outId == outId).firstOrNull;
    final squadNow = _currentSquad;
    final preview = planner.preview(_plan);
    final budget = preview.bankAfter +
        (existing == null ? planner.sellingPriceOf(outId) : existing.purchasePrice);
    final currentOccupant = existing?.inId ?? outId;
    final p = await pickPlayer(
      context,
      bootstrap: widget.bootstrap,
      fixtures: widget.fixtures,
      title: 'Replace ${out.webName}',
      lockPosition: true,
      initial: PlayerQuery(position: out.positionId, sort: PlayerSort.totalPoints),
      exclude: squadNow.toSet(),
      trailing: (p) => Fmt.price(p.nowCost),
      disabledReason: (p) {
        if (!planner.canReplace(currentOccupant, p, squadNow)) {
          return 'max ${widget.bootstrap.rules.teamLimit} per club';
        }
        if (p.nowCost > budget) return 'over budget';
        if (!p.canSelect) return 'unavailable';
        return null;
      },
    );
    if (p == null) return;
    setState(() {
      _plan.removeWhere((t) => t.outId == outId);
      if (p.id != outId) {
        _plan.add(PlannedTransfer(
          outId: outId,
          inId: p.id,
          sellingPrice: planner.sellingPriceOf(outId),
          purchasePrice: p.nowCost,
        ));
      }
    });
  }

  Future<void> _confirm(TransferPreview preview) async {
    final b = widget.bootstrap;
    final gw = b.nextEvent!;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ConfirmSheet(bootstrap: b, preview: preview, chip: _chip, gw: gw),
    );
    if (ok != true || !mounted) return;
    final entry = ref.read(sessionProvider).managerId!;
    setState(() => _submitting = true);
    try {
      await ref.read(repositoryProvider).submitTransfers(
            entryId: entry,
            event: gw.id,
            chip: _chip,
            transfers: [
              for (final t in preview.transfers)
                (inId: t.inId, outId: t.outId, purchasePrice: t.purchasePrice, sellingPrice: t.sellingPrice),
            ],
          );
      // Never assume success: re-read the squad and check every incoming
      // player is actually there.
      await Refresh.squad(ref);
      final mt = await ref.read(myTeamProvider.future);
      final ids = mt?.data.picks.map((p) => p.element).toSet() ?? {};
      final confirmed = preview.transfers.every((t) => ids.contains(t.inId));
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(confirmed ? Icons.check_circle_rounded : Icons.help_outline_rounded,
              color: confirmed ? AppColors.of(ctx).success : AppColors.of(ctx).warning),
          title: Text(confirmed ? 'Transfers confirmed' : 'Submitted — not yet visible'),
          content: Text(confirmed
              ? 'FPL has confirmed your ${preview.transfers.length} transfer(s) for ${gw.name}.'
              : 'FPL accepted the request, but the new players are not visible in your squad yet. Pull to refresh in a moment, or check the official site.'),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
      if (confirmed) setState(() => _plan.clear());
    } catch (e) {
      if (!mounted) return;
      final err = ApiException.from(e);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: Icon(Icons.error_outline_rounded, color: AppColors.of(ctx).danger),
          title: const Text('Transfers were not made'),
          content: Text(err.isAuthError
              ? 'Your session has expired. Sign in again and retry — nothing was changed.'
              : 'FPL rejected the request, so nothing was changed.\n\n${err.details ?? err.message}'),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bootstrap;
    final c = AppColors.of(context);
    final planner = _planner;
    final preview = planner.preview(_plan);
    final squad = preview.resultingSquad;
    final mt = widget.myTeam;
    final gw = b.nextEvent!;
    final outIds = _plan.map((t) => t.outId).toSet();
    final inIds = _plan.map((t) => t.inId).toSet();

    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
          children: [
            if (!_official)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.m),
                child: AppCard(
                  borderColor: c.warning.withValues(alpha: 0.5),
                  padding: const EdgeInsets.all(Gap.m),
                  child: Row(children: [
                    Icon(Icons.edit_note_rounded, color: c.warning),
                    const SizedBox(width: Gap.s),
                    Expanded(
                      child: Text(
                        'Planner mode: selling prices and free transfers are estimates because they are only visible when signed in. Sign in to confirm transfers.',
                        style: TextStyle(fontSize: 12.5, color: c.warning, fontWeight: FontWeight.w600),
                      ),
                    ),
                    TextButton(onPressed: () => context.push('/connect'), child: const Text('Sign in')),
                  ]),
                ),
              ),
            AppCard(
              child: Column(children: [
                Row(children: [
                  Expanded(child: StatTile(label: 'Deadline', value: gw.name.replaceAll('Gameweek', 'GW'), caption: Fmt.dateTime(gw.deadline))),
                  Expanded(
                    child: StatTile(
                      label: 'Bank after',
                      value: Fmt.price(preview.bankAfter),
                      valueColor: preview.bankAfter < 0 ? c.danger : null,
                      calculated: !_official,
                    ),
                  ),
                ]),
                const Divider(height: Gap.xl),
                Row(children: [
                  Expanded(
                    child: StatTile(
                      label: 'Free transfers',
                      value: preview.unlimited ? '∞' : '${preview.freeTransfers}',
                      caption: _official ? 'from FPL' : 'assumed',
                    ),
                  ),
                  Expanded(child: StatTile(label: 'Planned', value: '${_plan.length}')),
                  Expanded(
                    child: StatTile(
                      label: 'Points cost',
                      value: preview.pointsCost == 0 ? '0' : '-${preview.pointsCost}',
                      valueColor: preview.pointsCost > 0 ? c.danger : null,
                    ),
                  ),
                ]),
                if (!_official) ...[
                  const SizedBox(height: Gap.m),
                  Row(children: [
                    Text('Assume free transfers:', style: TextStyle(color: c.muted, fontSize: 12.5)),
                    const Spacer(),
                    IconButton(
                      onPressed: _assumedFree > 0 ? () => setState(() => _assumedFree--) : null,
                      icon: const Icon(Icons.remove_circle_outline_rounded),
                    ),
                    Text('$_assumedFree', style: const TextStyle(fontWeight: FontWeight.w800)),
                    IconButton(
                      onPressed: _assumedFree < 5 ? () => setState(() => _assumedFree++) : null,
                      icon: const Icon(Icons.add_circle_outline_rounded),
                    ),
                  ]),
                ],
              ]),
            ),
            if (mt != null && (_chipStatus('wildcard') != null || _chipStatus('freehit') != null)) ...[
              const SectionHeader('Transfer chips'),
              Wrap(spacing: 8, children: [
                for (final name in ['wildcard', 'freehit'])
                  if (_chipStatus(name) != null)
                    FilterChip(
                      avatar: const Icon(Icons.bolt_rounded, size: 16),
                      label: Text('Play ${Fmt.chipName(name)}'),
                      selected: _chip == name,
                      onSelected: (v) => setState(() => _chip = v ? name : null),
                    ),
              ]),
            ],
            if (_plan.isNotEmpty) ...[
              const SectionHeader('Proposed transfers'),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(children: [
                  for (final t in _plan)
                    ListTile(
                      title: Row(children: [
                        Icon(Icons.arrow_downward_rounded, size: 16, color: c.danger),
                        Flexible(child: Text(' ${b.player(t.outId)?.webName}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('  ${Fmt.price(t.sellingPrice)}', style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                      subtitle: Row(children: [
                        Icon(Icons.arrow_upward_rounded, size: 16, color: c.success),
                        Flexible(child: Text(' ${b.player(t.inId)?.webName}', style: const TextStyle(fontWeight: FontWeight.w700))),
                        Text('  ${Fmt.price(t.purchasePrice)}', style: TextStyle(color: c.muted, fontSize: 12)),
                      ]),
                      trailing: IconButton(
                        tooltip: 'Undo',
                        icon: const Icon(Icons.undo_rounded),
                        onPressed: () => setState(() => _plan.remove(t)),
                      ),
                    ),
                ]),
              ),
            ],
            if (_plan.isNotEmpty && preview.issues.isNotEmpty) ...[
              const SizedBox(height: Gap.m),
              AppCard(
                borderColor: c.danger.withValues(alpha: 0.5),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final i in preview.issues)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(Icons.error_outline_rounded, size: 16, color: c.danger),
                        const SizedBox(width: 6),
                        Expanded(child: Text(i.message, style: TextStyle(color: c.danger, fontSize: 13))),
                      ]),
                    ),
                ]),
              ),
            ],
            const SectionHeader('Your squad', subtitle: 'Tap a player to transfer them out'),
            AppCard(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Column(children: [
                for (final pos in b.positions) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, 0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(pos.plural.toUpperCase(),
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: c.muted, letterSpacing: 0.6)),
                    ),
                  ),
                  for (final id in squad.where((id) => b.player(id)?.positionId == pos.id))
                    Builder(builder: (context) {
                      final p = b.player(id)!;
                      final incoming = inIds.contains(id);
                      final origOut = _plan.where((t) => t.inId == id).firstOrNull?.outId;
                      return PlayerTile(
                        player: p,
                        bootstrap: b,
                        fixtures: widget.fixtures,
                        selected: incoming,
                        subtitleExtra: incoming
                            ? 'in for ${b.player(origOut ?? 0)?.webName}'
                            : _official
                                ? 'sell ${Fmt.price(planner.sellingPriceOf(id))}'
                                : null,
                        trailing: '${p.totalPoints}',
                        trailingLabel: 'pts',
                        onTap: () => _replace(origOut ?? id),
                      );
                    }),
                ],
              ]),
            ),
            if (outIds.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: Gap.m),
                child: Text(
                  'Rules: 15 players (2 GK, 5 DEF, 5 MID, 3 FWD), max ${b.rules.teamLimit} per club, each extra transfer costs ${mt?.transfers.cost ?? 4} points.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.muted, fontSize: 12),
                ),
              ),
          ],
        ),
      ),
      SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.m),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(top: BorderSide(color: c.cardBorder)),
          ),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _plan.isEmpty || _submitting ? null : () => setState(() => _plan.clear()),
                child: const Text('Reset'),
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              flex: 2,
              child: FilledButton(
                key: const Key('review_transfers'),
                onPressed: !_official || !preview.isValid || _submitting ? null : () => _confirm(preview),
                child: _submitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(_official ? 'Review & confirm' : 'Sign in to confirm'),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

class _ConfirmSheet extends StatelessWidget {
  const _ConfirmSheet({required this.bootstrap, required this.preview, required this.chip, required this.gw});
  final Bootstrap bootstrap;
  final TransferPreview preview;
  final String? chip;
  final GameEvent gw;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final t = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Confirm transfers', style: t.titleLarge),
          const SizedBox(height: 4),
          Text('For ${gw.name} · deadline ${Fmt.dateTime(gw.deadline)}', style: TextStyle(color: c.muted)),
          const SizedBox(height: Gap.l),
          for (final x in preview.transfers)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(children: [
                Expanded(
                  child: Text(bootstrap.player(x.outId)?.webName ?? '',
                      style: TextStyle(color: c.danger, fontWeight: FontWeight.w700)),
                ),
                const Icon(Icons.arrow_forward_rounded, size: 16),
                Expanded(
                  child: Text(bootstrap.player(x.inId)?.webName ?? '',
                      textAlign: TextAlign.right,
                      style: TextStyle(color: c.success, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
          const Divider(height: Gap.xl),
          Row(children: [
            const Expanded(child: Text('Remaining bank')),
            Text(Fmt.price(preview.bankAfter), style: const TextStyle(fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            const Expanded(child: Text('Points deduction')),
            Text(preview.pointsCost == 0 ? 'None' : '-${preview.pointsCost} pts',
                style: TextStyle(
                    fontWeight: FontWeight.w800, color: preview.pointsCost > 0 ? c.danger : null)),
          ]),
          if (chip != null) ...[
            const SizedBox(height: 6),
            Row(children: [
              const Expanded(child: Text('Chip')),
              Pill(Fmt.chipName(chip), icon: Icons.bolt_rounded),
            ]),
          ],
          const SizedBox(height: Gap.l),
          Text(
            'Transfers are final once confirmed and are sent to the official Fantasy Premier League service.',
            style: TextStyle(color: c.muted, fontSize: 12),
          ),
          const SizedBox(height: Gap.l),
          FilledButton(
            key: const Key('confirm_transfers'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm transfers'),
          ),
          const SizedBox(height: Gap.s),
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
        ]),
      ),
    );
  }
}
