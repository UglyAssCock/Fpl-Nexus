import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../data/models/picks.dart';
import '../../domain/fixture_difficulty.dart';
import '../../domain/lineup.dart';
import '../../state/core_providers.dart';
import '../../state/data_providers.dart';
import '../../state/refreshers.dart';
import '../../state/session.dart';
import '../../ui/theme/app_theme.dart';
import '../../ui/widgets/common.dart';
import '../../ui/widgets/pitch.dart';
import '../../ui/widgets/player_tile.dart';
import '../../ui/widgets/states.dart';
import 'gw_points.dart';

class MyTeamScreen extends ConsumerWidget {
  const MyTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (!session.hasManager) {
      return Scaffold(
        appBar: AppBar(title: const Text('My Team')),
        body: EmptyView(
          icon: Icons.stadium_rounded,
          title: 'No team connected',
          message: 'Connect your FPL Manager ID or sign in to see your squad on the pitch.',
          action: 'Connect',
          onAction: () => context.push('/connect'),
        ),
      );
    }
    final boot = ref.watch(bootstrapProvider);
    final squad = ref.watch(mySquadProvider);
    final fixtures = ref.watch(fixturesProvider).value?.data ?? const <Fixture>[];
    final pickTeam = AsyncView(
      value: boot,
      onRetry: () => ref.invalidate(bootstrapProvider),
      data: (b) => AsyncView(
        value: squad,
        onRetry: () => Refresh.squad(ref),
        data: (s) => s == null
            ? const EmptyView(
                icon: Icons.hourglass_empty_rounded,
                title: 'No squad yet',
                message: 'Your squad appears here once the first gameweek deadline has passed.')
            : RefreshIndicator(
                onRefresh: () => Refresh.squad(ref),
                child: _SquadEditor(
                  key: ValueKey('${s.event}-${s.fetchedAt.millisecondsSinceEpoch}'),
                  bootstrap: b.data,
                  squad: s,
                  fixtures: fixtures,
                  signedIn: session.signedIn,
                ),
              ),
      ),
    );
    final points = AsyncView(
      value: boot,
      onRetry: () => ref.invalidate(bootstrapProvider),
      data: (b) => RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(historyProvider(session.managerId!));
          ref.invalidate(picksProvider);
          ref.invalidate(liveProvider);
        },
        child: ListView(
          key: const Key('my_team_points'),
          padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
          children: [
            GwPointsView(bootstrap: b.data, entryId: session.managerId!, initialGw: b.data.currentGw),
          ],
        ),
      ),
    );
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Team'),
          actions: [
            IconButton(
              tooltip: 'Transfers',
              onPressed: () => context.go('/transfers'),
              icon: const Icon(Icons.swap_horiz_rounded),
            ),
            IconButton(
              tooltip: 'Chips',
              onPressed: () => context.push('/chips'),
              icon: const Icon(Icons.bolt_rounded),
            ),
          ],
          bottom: const TabBar(tabs: [
            Tab(key: Key('tab_pick_team'), text: 'Pick Team'),
            Tab(key: Key('tab_gw_points'), text: 'Points'),
          ]),
        ),
        body: TabBarView(
          physics: const NeverScrollableScrollPhysics(),
          children: [pickTeam, points],
        ),
      ),
    );
  }
}

class _SquadEditor extends ConsumerStatefulWidget {
  const _SquadEditor({
    super.key,
    required this.bootstrap,
    required this.squad,
    required this.fixtures,
    required this.signedIn,
  });

  final Bootstrap bootstrap;
  final SquadView squad;
  final List<Fixture> fixtures;
  final bool signedIn;

  @override
  ConsumerState<_SquadEditor> createState() => _SquadEditorState();
}

class _SquadEditorState extends ConsumerState<_SquadEditor> {
  late List<Pick> _picks = widget.squad.picks;
  bool _pitch = true;
  int? _swapFrom;
  Set<int> _swapTargets = {};
  bool _saving = false;

  LineupEditor get _editor => LineupEditor(widget.bootstrap);
  bool get _editable => widget.signedIn && widget.squad.isUpcoming;

  /// The line-up can be rearranged (dragged / substituted) for the next
  /// deadline. Saving still requires an authenticated session.
  bool get _canArrange => widget.squad.isUpcoming || widget.bootstrap.nextEvent != null;

  void _drop(int from, int to) {
    final swapped = _editor.swap(_picks, from, to);
    if (swapped == null) return;
    setState(() {
      _picks = swapped;
      _swapFrom = null;
      _swapTargets = {};
    });
  }

  bool get _dirty {
    final a = widget.squad.picks;
    if (a.length != _picks.length) return true;
    for (var i = 0; i < a.length; i++) {
      final x = a[i], y = _picks[i];
      if (x.element != y.element ||
          x.position != y.position ||
          x.isCaptain != y.isCaptain ||
          x.isViceCaptain != y.isViceCaptain) {
        return true;
      }
    }
    return false;
  }

  Map<int, List<TeamFixtureCell>> _nextFixtures() {
    final fd = FixtureDifficulty(widget.bootstrap, widget.fixtures);
    return {
      for (final p in _picks)
        p.element: fd.upcomingForTeam(widget.bootstrap.player(p.element)?.teamId ?? 0, limit: 1),
    };
  }

  void _onTap(Pick pick) {
    if (_swapFrom != null) {
      if (_swapTargets.contains(pick.element)) {
        final swapped = _editor.swap(_picks, _swapFrom!, pick.element);
        if (swapped != null) setState(() => _picks = swapped);
      }
      setState(() {
        _swapFrom = null;
        _swapTargets = {};
      });
      return;
    }
    _showActions(pick);
  }

  Future<void> _showActions(Pick pick) async {
    final p = widget.bootstrap.player(pick.element);
    if (p == null) return;
    final action = await showModalBottomSheet<String>(
      context: context, useRootNavigator: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          PlayerTile(player: p, bootstrap: widget.bootstrap, fixtures: widget.fixtures),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.person_search_rounded),
            title: const Text('View player profile'),
            onTap: () => Navigator.pop(ctx, 'profile'),
          ),
          if (_editable && pick.isStarter && !pick.isCaptain)
            ListTile(
              leading: const Icon(Icons.copyright_rounded),
              title: const Text('Make captain'),
              onTap: () => Navigator.pop(ctx, 'captain'),
            ),
          if (_editable && pick.isStarter && !pick.isViceCaptain)
            ListTile(
              leading: const Icon(Icons.verified_outlined),
              title: const Text('Make vice-captain'),
              onTap: () => Navigator.pop(ctx, 'vice'),
            ),
          if (_canArrange)
            ListTile(
              leading: const Icon(Icons.swap_vert_rounded),
              title: Text(pick.isStarter ? 'Substitute' : 'Bring into team'),
              onTap: () => Navigator.pop(ctx, 'swap'),
            ),
          if (!_editable && widget.signedIn == false)
            ListTile(
              leading: const Icon(Icons.lock_outline_rounded),
              title: const Text('Sign in to edit your line-up'),
              onTap: () => Navigator.pop(ctx, 'signin'),
            ),
          const SizedBox(height: Gap.s),
        ]),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'profile':
        context.push('/player/${pick.element}');
      case 'captain':
        setState(() => _picks = _editor.setCaptain(_picks, pick.element));
      case 'vice':
        setState(() => _picks = _editor.setViceCaptain(_picks, pick.element));
      case 'swap':
        final targets = _editor.validSwaps(_picks, pick.element).toSet();
        if (targets.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
              content: Text('No valid substitution keeps a legal formation.')));
          return;
        }
        setState(() {
          _swapFrom = pick.element;
          _swapTargets = targets;
        });
      case 'signin':
        context.push('/connect');
    }
  }

  Future<void> _save() async {
    final entry = ref.read(sessionProvider).managerId;
    if (entry == null) return;
    final normalised = _editor.normalise(_picks);
    if (!_editor.isValidFormation(normalised)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Formation is not valid.')));
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(repositoryProvider).saveTeam(entryId: entry, picks: normalised);
      // Verify by re-reading the squad from FPL.
      await Refresh.squad(ref);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Line-up saved and confirmed by FPL.')));
    } catch (e) {
      if (!mounted) return;
      final err = ApiException.from(e);
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('FPL did not save your team'),
          content: Text(err.details ?? err.message),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.bootstrap;
    final s = widget.squad;
    final c = AppColors.of(context);
    final next = _nextFixtures();
    final ev = b.eventById(s.event);
    final history = s.gwPicks?.history;
    final mt = s.myTeam;

    PickLabel label(Pick p, player) {
      if (s.isUpcoming) {
        final f = next[p.element]?.firstOrNull;
        if (f == null) return (top: '', bottom: 'Blank', bottomColor: null);
        return (
          top: Fmt.price(player?.nowCost ?? 0),
          bottom: '${b.teamShort(f.opponent)} (${f.isHome ? 'H' : 'A'})',
          bottomColor: c.fdrColor(f.difficulty),
        );
      }
      final pts = (player?.eventPoints ?? 0) * (p.multiplier == 0 ? 1 : p.multiplier);
      return (top: Fmt.price(player?.nowCost ?? 0), bottom: '$pts pts', bottomColor: null);
    }

    return ListView(
      key: const Key('my_team_pick'),
      padding: const EdgeInsets.fromLTRB(Gap.page, Gap.m, Gap.page, Gap.xxl),
      children: [
        if (s.offline) OfflineBanner(fetchedAt: s.fetchedAt),
        AppCard(
          child: Row(children: [
            Expanded(
              child: StatTile(
                label: s.isUpcoming ? 'Upcoming' : 'Gameweek',
                value: ev?.name.replaceAll('Gameweek', 'GW') ?? 'GW ${s.event}',
                caption: s.isUpcoming ? 'Deadline ${Fmt.dateTime(ev?.deadline)}' : (ev?.finished == true ? 'Final' : 'Live / provisional'),
              ),
            ),
            if (!s.isUpcoming && history != null)
              Expanded(child: StatTile(label: 'Points', value: '${history.points}')),
            if (mt != null)
              Expanded(child: StatTile(label: 'Bank', value: Fmt.price(mt.transfers.bank))),
            Expanded(
              child: StatTile(label: 'Formation', value: LineupEditor(b).formation(_picks)),
            ),
          ]),
        ),
        const SizedBox(height: Gap.m),
        Row(children: [
          if (s.activeChip != null) Pill('${Fmt.chipName(s.activeChip)} active', icon: Icons.bolt_rounded),
          const Spacer(),
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, icon: Icon(Icons.stadium_rounded), label: Text('Pitch')),
              ButtonSegment(value: false, icon: Icon(Icons.view_list_rounded), label: Text('List')),
            ],
            selected: {_pitch},
            onSelectionChanged: (v) => setState(() => _pitch = v.first),
          ),
        ]),
        const SizedBox(height: Gap.m),
        if (_swapFrom != null)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: Row(children: [
              Icon(Icons.touch_app_rounded, size: 18, color: c.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Tap a highlighted player to swap with ${b.player(_swapFrom!)?.webName}.',
                    style: TextStyle(color: c.muted, fontSize: 13)),
              ),
              TextButton(
                onPressed: () => setState(() {
                  _swapFrom = null;
                  _swapTargets = {};
                }),
                child: const Text('Cancel'),
              ),
            ]),
          ),
        if (_swapFrom == null && _pitch && _canArrange)
          Padding(
            padding: const EdgeInsets.only(bottom: Gap.s),
            child: Row(children: [
              Icon(Icons.pan_tool_alt_rounded, size: 17, color: c.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Long-press a player and drag onto another to substitute.',
                    key: const Key('drag_hint'),
                    style: TextStyle(color: c.muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          child: _pitch
              ? PitchView(
                  key: const ValueKey('pitch'),
                  bootstrap: b,
                  picks: _picks,
                  label: label,
                  onTap: _onTap,
                  selected: _swapFrom,
                  highlighted: _swapTargets,
                  dragTargets: _canArrange
                      ? (e) => _editor.validSwaps(_picks, e).toSet()
                      : null,
                  onDrop: _canArrange ? _drop : null,
                  dimmed: _swapFrom == null
                      ? const {}
                      : _picks
                          .map((p) => p.element)
                          .where((e) => e != _swapFrom && !_swapTargets.contains(e))
                          .toSet(),
                )
              : _ListView(
                  key: const ValueKey('list'),
                  bootstrap: b,
                  picks: _picks,
                  fixtures: widget.fixtures,
                  showGwPoints: !s.isUpcoming,
                  onTap: _onTap,
                  swapTargets: _swapTargets,
                  selected: _swapFrom,
                ),
        ),
        const SizedBox(height: Gap.m),
        if (_canArrange && (_editable || _dirty))
          AnimatedSize(
            duration: const Duration(milliseconds: 200),
            child: _dirty
                ? Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _picks = widget.squad.picks),
                        child: const Text('Reset'),
                      ),
                    ),
                    const SizedBox(width: Gap.m),
                    Expanded(
                      child: FilledButton(
                        key: const Key('save_lineup'),
                        onPressed: _saving
                            ? null
                            : _editable
                                ? _save
                                : () => context.push('/connect'),
                        child: _saving
                            ? const SizedBox(
                                width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                            : Text(_editable ? 'Save line-up' : 'Sign in to save'),
                      ),
                    ),
                  ])
                : const SizedBox.shrink(),
          ),
        if (!_editable && !_dirty)
          _InfoNote(
            text: widget.signedIn
                ? 'Showing your team for the current gameweek.'
                : 'Your latest public team. You can rearrange it here to plan; sign in with your Premier League account to save captain, bench and transfers to FPL.',
            action: widget.signedIn ? null : 'Sign in',
            onAction: () => context.push('/connect'),
          ),
        const SizedBox(height: Gap.s),
        Center(child: FreshnessBadge(fetchedAt: s.fetchedAt, offline: s.offline)),
      ],
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.text, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return AppCard(
      padding: const EdgeInsets.all(Gap.m),
      child: Row(children: [
        Icon(Icons.info_outline_rounded, color: c.muted, size: 20),
        const SizedBox(width: Gap.s),
        Expanded(child: Text(text, style: TextStyle(fontSize: 12.5, color: c.muted))),
        if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
      ]),
    );
  }
}

class _ListView extends StatelessWidget {
  const _ListView({
    super.key,
    required this.bootstrap,
    required this.picks,
    required this.fixtures,
    required this.showGwPoints,
    required this.onTap,
    required this.swapTargets,
    required this.selected,
  });

  final Bootstrap bootstrap;
  final List<Pick> picks;
  final List<Fixture> fixtures;
  final bool showGwPoints;
  final void Function(Pick) onTap;
  final Set<int> swapTargets;
  final int? selected;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    Widget section(String title, Iterable<Pick> list) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.l, Gap.m, Gap.l, Gap.xs),
              child: Text(title,
                  style: TextStyle(
                      fontSize: 11.5, fontWeight: FontWeight.w800, color: c.muted, letterSpacing: 0.6)),
            ),
            for (final p in list)
              if (bootstrap.player(p.element) != null)
                PlayerTile(
                  player: bootstrap.player(p.element)!,
                  bootstrap: bootstrap,
                  fixtures: fixtures,
                  selected: swapTargets.contains(p.element) || selected == p.element,
                  subtitleExtra: p.isCaptain ? 'Captain' : p.isViceCaptain ? 'Vice' : null,
                  trailing: showGwPoints
                      ? '${bootstrap.player(p.element)!.eventPoints * (p.multiplier == 0 ? 1 : p.multiplier)}'
                      : '${bootstrap.player(p.element)!.totalPoints}',
                  trailingLabel: showGwPoints ? 'GW pts' : 'total',
                  onTap: () => onTap(p),
                ),
          ],
        );
    final starters = picks.where((p) => p.isStarter).toList()
      ..sort((a, b) => (bootstrap.player(a.element)?.positionId ?? 0)
          .compareTo(bootstrap.player(b.element)?.positionId ?? 0));
    return AppCard(
      padding: const EdgeInsets.only(bottom: Gap.s),
      child: Column(children: [
        section('STARTING XI', starters),
        section('BENCH', picks.where((p) => p.isBench)),
      ]),
    );
  }
}
