import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../ads/ad_widgets.dart';
import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/my_team.dart';
import '../../domain/fixture_difficulty.dart';
import '../../domain/player_query.dart';
import '../../domain/transfer_planner.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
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

  /// Original squad ids whose slot has been emptied but not yet refilled.
  final Set<int> _removed = {};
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
    final freed = _removed
        .where((r) => r != outId)
        .fold<int>(0, (sum, r) => sum + planner.sellingPriceOf(r));
    final budget = preview.bankAfter +
        freed +
        (existing == null ? planner.sellingPriceOf(outId) : existing.purchasePrice);
    final currentOccupant = existing?.inId ?? outId;
    final p = await pickPlayer(
      context,
      bootstrap: widget.bootstrap,
      fixtures: widget.fixtures,
      title: 'Replace ${out.webName}',
      lockPosition: true,
      initial: PlayerQuery(position: out.positionId, sort: PlayerSort.totalPoints),
      // The player being replaced stays pickable so a removal can be undone.
      exclude: squadNow.toSet()..remove(outId),
      trailing: (p) => Fmt.price(p.nowCost),
      disabledReason: (p) {
        if (p.id == outId) return null;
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
      _removed.remove(outId);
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

  /// Original squad id of the slot currently holding [id].
  int _originOf(int id) => _plan.where((t) => t.inId == id).firstOrNull?.outId ?? id;

  void _remove(int id) {
    final origin = _originOf(id);
    setState(() {
      _plan.removeWhere((t) => t.outId == origin);
      _removed.add(origin);
    });
  }

  void _undo(int id) {
    final origin = _originOf(id);
    setState(() {
      _plan.removeWhere((t) => t.outId == origin);
      _removed.remove(origin);
    });
  }

  Future<void> _onSlotTap(int id) async {
    final b = widget.bootstrap;
    final p = b.player(id);
    if (p == null) return;
    final origin = _originOf(id);
    final incoming = origin != id;
    final action = await showModalBottomSheet<String>(
      context: context, useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PlayerTile(player: p, bootstrap: b, fixtures: widget.fixtures),
          const Divider(),
          ListTile(
            key: const Key('slot_replace'),
            leading: const Icon(Icons.swap_horiz_rounded),
            title: Text('Replace ${p.webName}'),
            subtitle: Text(_official
                ? 'Sells for ${Fmt.price(_planner.sellingPriceOf(origin))}'
                : 'Pick a ${b.positionShort(p.positionId)} within budget'),
            onTap: () => Navigator.pop(ctx, 'replace'),
          ),
          ListTile(
            key: const Key('slot_remove'),
            leading: const Icon(Icons.person_remove_rounded),
            title: const Text('Remove from squad'),
            subtitle: const Text('Leaves an empty slot to fill later'),
            onTap: () => Navigator.pop(ctx, 'remove'),
          ),
          if (incoming)
            ListTile(
              key: const Key('slot_undo'),
              leading: const Icon(Icons.undo_rounded),
              title: Text('Undo — keep ${b.player(origin)?.webName ?? 'original player'}'),
              onTap: () => Navigator.pop(ctx, 'undo'),
            ),
          ListTile(
            leading: const Icon(Icons.person_search_rounded),
            title: const Text('View player profile'),
            onTap: () => Navigator.pop(ctx, 'profile'),
          ),
          const SizedBox(height: Gap.s),
        ]),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'replace':
        await _replace(origin);
      case 'remove':
        _remove(id);
      case 'undo':
        _undo(id);
      case 'profile':
        context.push('/player/$id');
    }
  }

  Future<void> _confirm(TransferPreview preview) async {
    final b = widget.bootstrap;
    final gw = b.nextEvent!;
    final ok = await showModalBottomSheet<bool>(
      context: context, useRootNavigator: true,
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
      if (confirmed) {
        setState(() {
          _plan.clear();
          _removed.clear();
        });
      }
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
    final inIds = _plan.map((t) => t.inId).toSet();
    final freed = _removed.fold<int>(0, (sum, r) => sum + planner.sellingPriceOf(r));
    final bank = preview.bankAfter + freed;
    final fd = FixtureDifficulty(b, widget.fixtures);
    final nonEmptyIssues = _plan.isEmpty ? const <TransferIssue>[] : preview.issues
        .where((i) => _removed.isEmpty ||
            (i.kind != TransferIssueKind.squadSize && i.kind != TransferIssueKind.positionCount))
        .toList();

    Widget slot(int id) {
      final p = b.player(id);
      if (p == null) return const SizedBox.shrink();
      if (_removed.contains(id)) {
        return EmptyPitchSlot(
          key: ValueKey('empty_$id'),
          position: b.positionShort(p.positionId),
          outName: p.webName,
          onTap: () => _replace(id),
        );
      }
      final f = fd.upcomingForTeam(p.teamId, limit: 1).firstOrNull;
      final incoming = inIds.contains(id);
      return PitchSlot(
        key: ValueKey('tslot_$id'),
        shirtTeam: b.teamShort(p.teamId),
        goalkeeper: p.positionId == 1,
        name: p.webName,
        top: Fmt.price(_official && !incoming ? planner.sellingPriceOf(id) : p.nowCost),
        bottom: f == null ? 'Blank' : '${b.teamShort(f.opponent)} (${f.isHome ? 'H' : 'A'})',
        bottomColor: f == null ? null : c.fdrColor(f.difficulty),
        captain: false,
        vice: false,
        selected: false,
        highlighted: incoming,
        dimmed: false,
        flagged: p.isFlagged,
        chance: p.chanceNextRound,
        badge: incoming
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: c.highlight,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: const Color(0xFF0B0B12), width: 1.4),
                ),
                child: Text('IN',
                    style: TextStyle(
                        fontFamily: AppFonts.display, fontSize: 8.5, color: c.onHighlight)),
              )
            : null,
        onTap: () => _onSlotTap(id),
      );
    }

    return Column(children: [
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Gap.page, 0, Gap.page, Gap.xl),
          children: [
            if (!_official)
              Padding(
                padding: const EdgeInsets.only(bottom: Gap.s),
                child: AppCard(
                  key: const Key('planner_mode'),
                  color: c.highlight.withValues(alpha: 0.25),
                  padding: const EdgeInsets.fromLTRB(Gap.m, Gap.s, Gap.xs, Gap.s),
                  child: Row(children: [
                    const Icon(Icons.edit_note_rounded),
                    const SizedBox(width: Gap.s),
                    const Expanded(
                      child: Text(
                        'Planner mode: selling prices and free transfers are estimates until you sign in.',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(onPressed: () => context.push('/connect'), child: const Text('SIGN IN')),
                  ]),
                ),
              ),
            Row(children: [
              Expanded(
                child: _SummaryBox(
                  key: const Key('summary_free'),
                  label: 'Free transfers',
                  value: preview.unlimited ? '∞' : '${preview.freeTransfers}',
                  caption: _official ? 'from FPL' : 'assumed',
                  onMinus: !_official && _assumedFree > 0 ? () => setState(() => _assumedFree--) : null,
                  onPlus: !_official && _assumedFree < 5 ? () => setState(() => _assumedFree++) : null,
                ),
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: _SummaryBox(
                  key: const Key('summary_cost'),
                  label: 'Cost',
                  value: preview.pointsCost == 0 ? '0 pts' : '-${preview.pointsCost} pts',
                  valueColor: preview.pointsCost > 0 ? c.danger : null,
                  caption: '${_plan.length} planned',
                ),
              ),
              const SizedBox(width: Gap.s),
              Expanded(
                child: _SummaryBox(
                  key: const Key('summary_bank'),
                  label: 'Bank',
                  value: Fmt.price(bank),
                  valueColor: bank < 0 ? c.danger : null,
                  caption: _official ? 'after transfers' : 'estimated',
                  highlight: true,
                ),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.s, Gap.xs, Gap.s),
              child: Row(children: [
                Icon(Icons.timer_outlined, size: 16, color: c.muted),
                const SizedBox(width: 5),
                Expanded(
                  child: Text('${gw.name} deadline · ${Fmt.dateTime(gw.deadline)}',
                      style: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w700)),
                ),
              ]),
            ),
            if (mt != null && (_chipStatus('wildcard') != null || _chipStatus('freehit') != null)) ...[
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
              const SizedBox(height: Gap.s),
            ],
            SquadPitch(
              key: const Key('transfer_pitch'),
              rows: [
                for (final pos in b.positions)
                  if (squad.any((id) => b.player(id)?.positionId == pos.id))
                    [for (final id in squad.where((id) => b.player(id)?.positionId == pos.id)) slot(id)],
              ],
            ),
            if (nonEmptyIssues.isNotEmpty) ...[
              const SizedBox(height: Gap.s),
              AppCard(
                borderColor: c.danger,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final i in nonEmptyIssues)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(children: [
                        Icon(Icons.error_outline_rounded, size: 16, color: c.danger),
                        const SizedBox(width: 6),
                        Expanded(child: Text(i.message, style: TextStyle(color: c.danger, fontSize: 13, fontWeight: FontWeight.w700))),
                      ]),
                    ),
                ]),
              ),
            ],
            Padding(
              padding: const EdgeInsets.only(top: Gap.s),
              child: Text(
                'Tap a player to replace or remove them. 15 players (2 GK, 5 DEF, 5 MID, 3 FWD), max ${b.rules.teamLimit} per club, each extra transfer costs ${mt?.transfers.cost ?? 4} points.',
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
            color: c.card,
            border: Border(top: BorderSide(color: c.ink, width: Gap.stroke)),
          ),
          child: Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: (_plan.isEmpty && _removed.isEmpty) || _submitting
                    ? null
                    : () => setState(() {
                          _plan.clear();
                          _removed.clear();
                        }),
                child: const Text('Reset'),
              ),
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              flex: 2,
              child: FilledButton(
                key: const Key('review_transfers'),
                onPressed: _submitting
                    ? null
                    : !_official
                        ? () => context.push('/connect')
                        : _removed.isNotEmpty || !preview.isValid
                            ? null
                            : () => _confirm(preview),
                child: _submitting
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(!_official
                        ? 'Sign in to confirm'
                        : _removed.isNotEmpty
                            ? 'Fill ${_removed.length} empty slot${_removed.length == 1 ? '' : 's'}'
                            : 'Review & confirm'),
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

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.valueColor,
    this.onMinus,
    this.onPlus,
    this.highlight = false,
  });
  final String label;
  final String value;
  final String? caption;
  final Color? valueColor;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final fg = highlight ? c.onHighlight : Theme.of(context).colorScheme.onSurface;
    final stepper = onMinus != null || onPlus != null;
    return AppCard(
      color: highlight ? c.highlight : null,
      padding: const EdgeInsets.fromLTRB(Gap.s + 2, Gap.s, Gap.s, Gap.s),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                color: highlight ? c.onHighlight : c.muted)),
        const SizedBox(height: 3),
        Row(children: [
          if (stepper)
            _Step(icon: Icons.remove_rounded, onTap: onMinus, tooltip: 'Fewer free transfers'),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: stepper ? 4 : 0),
                child: Text(value,
                    style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: 19,
                        color: (highlight ? null : valueColor) ?? fg)),
              ),
            ),
          ),
          if (stepper) _Step(icon: Icons.add_rounded, onTap: onPlus, tooltip: 'More free transfers'),
        ]),
        if (caption != null)
          Text(caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: highlight ? c.onHighlight.withValues(alpha: 0.75) : c.muted)),
      ]),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.onTap, required this.tooltip});
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: onTap == null ? c.cardBorder : c.highlight,
            border: Border.all(color: c.ink, width: 1.6),
          ),
          child: Icon(icon, size: 15, color: c.onHighlight),
        ),
      ),
    );
  }
}
