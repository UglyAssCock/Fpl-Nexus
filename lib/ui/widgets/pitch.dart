import 'package:material_ui/material_ui.dart';

import '../../data/models/bootstrap.dart';
import '../../data/models/picks.dart';
import '../theme/app_theme.dart';
import 'shirt.dart';

typedef PickLabel = ({String top, String bottom, Color? bottomColor});

/// Football pitch with the starting XI by position and the bench beneath.
///
/// When [dragTargets] and [onDrop] are given, players can be long-pressed and
/// dragged onto another slot (for example a bench player onto a starter).
/// While dragging, the valid drop targets are highlighted and the rest dimmed.
class PitchView extends StatefulWidget {
  const PitchView({
    super.key,
    required this.bootstrap,
    required this.picks,
    required this.label,
    this.onTap,
    this.selected,
    this.highlighted = const {},
    this.dimmed = const {},
    this.badges,
    this.dragTargets,
    this.onDrop,
  });

  final Bootstrap bootstrap;
  final List<Pick> picks;
  final PickLabel Function(Pick pick, Player? player) label;
  final void Function(Pick pick)? onTap;
  final int? selected;
  final Set<int> highlighted;
  final Set<int> dimmed;

  /// Extra corner badge per pick (e.g. auto-sub arrows).
  final Widget? Function(Pick pick)? badges;

  /// Valid drop targets for a dragged element.
  final Set<int> Function(int element)? dragTargets;

  /// Called when [from] is dropped onto [to].
  final void Function(int from, int to)? onDrop;

  @override
  State<PitchView> createState() => _PitchViewState();
}

class _PitchViewState extends State<PitchView> {
  int? _dragging;
  Set<int> _targets = const {};

  bool get _canDrag => widget.dragTargets != null && widget.onDrop != null;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final b = widget.bootstrap;
    final starters = widget.picks.where((p) => p.isStarter).toList();
    final bench = widget.picks.where((p) => p.isBench).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    List<Pick> row(int pos) =>
        starters.where((p) => b.player(p.element)?.positionId == pos).toList();

    return Column(children: [
      Container(
        margin: EdgeInsets.only(right: Gap.shadow.dx, bottom: Gap.shadow.dy),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Gap.radius),
          border: Border.all(color: c.ink, width: Gap.stroke),
          boxShadow: [BoxShadow(color: c.shadow, offset: Gap.shadow, blurRadius: 0)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(Gap.radius - Gap.stroke),
          child: CustomPaint(
            painter: _PitchPainter(c.pitchTop, c.pitchBottom, c.pitchLine),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: Gap.xs),
              child: Column(children: [
                for (final pos in [1, 2, 3, 4])
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [for (final p in row(pos)) _slot(context, p)],
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: Gap.s),
      Container(
        key: const Key('pitch_bench'),
        margin: EdgeInsets.only(right: Gap.shadow.dx, bottom: Gap.shadow.dy),
        padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: Gap.xs),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(Gap.radius),
          border: Border.all(color: c.ink, width: Gap.stroke),
          boxShadow: [BoxShadow(color: c.shadow, offset: Gap.shadow, blurRadius: 0)],
        ),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: c.highlight,
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: c.ink, width: 1.6),
            ),
            child: Text('BENCH',
                style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: 10.5,
                    color: c.onHighlight,
                    letterSpacing: 1)),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [for (final p in bench) _slot(context, p, onBench: true)],
          ),
        ]),
      ),
    ]);
  }

  Widget _slot(BuildContext context, Pick p, {bool onBench = false}) {
    final b = widget.bootstrap;
    final player = b.player(p.element);
    final l = widget.label(p, player);
    final dragging = _dragging != null;
    Widget build({bool hovered = false, bool ghost = false}) => PitchSlot(
          key: ValueKey('slot_${p.element}'),
          shirtTeam: b.teamShort(player?.teamId ?? 0),
          goalkeeper: player?.positionId == 1,
          name: player?.webName ?? '#${p.element}',
          bottom: l.bottom,
          bottomColor: l.bottomColor,
          top: l.top,
          onBench: onBench,
          captain: p.isCaptain,
          vice: p.isViceCaptain,
          selected: widget.selected == p.element || hovered,
          highlighted: dragging
              ? _targets.contains(p.element)
              : widget.highlighted.contains(p.element),
          dimmed: ghost ||
              (dragging
                  ? p.element != _dragging && !_targets.contains(p.element)
                  : widget.dimmed.contains(p.element)),
          flagged: player?.isFlagged ?? false,
          chance: player?.chanceNextRound,
          badge: widget.badges?.call(p),
          onTap: widget.onTap == null ? null : () => widget.onTap!(p),
        );

    if (!_canDrag) return Expanded(child: _capped(build()));

    final width = MediaQuery.sizeOf(context).width;
    return Expanded(
      child: _capped(DragTarget<int>(
        onWillAcceptWithDetails: (d) => d.data != p.element && _targets.contains(p.element),
        onAcceptWithDetails: (d) => widget.onDrop!(d.data, p.element),
        builder: (context, candidate, _) => LongPressDraggable<int>(
          key: ValueKey('drag_${p.element}'),
          data: p.element,
          delay: const Duration(milliseconds: 220),
          hapticFeedbackOnStart: true,
          onDragStarted: () => setState(() {
            _dragging = p.element;
            _targets = widget.dragTargets!(p.element);
          }),
          onDragEnd: (_) => setState(() {
            _dragging = null;
            _targets = const {};
          }),
          feedback: Material(
            type: MaterialType.transparency,
            child: Transform.scale(
              scale: 1.12,
              child: SizedBox(
                width: width / 5.4,
                child: PitchSlot(
                  shirtTeam: b.teamShort(player?.teamId ?? 0),
                  goalkeeper: player?.positionId == 1,
                  name: player?.webName ?? '#${p.element}',
                  bottom: l.bottom,
                  bottomColor: l.bottomColor,
                  top: '',
                  captain: p.isCaptain,
                  vice: p.isViceCaptain,
                  selected: true,
                  highlighted: false,
                  dimmed: false,
                  flagged: false,
                  chance: null,
                  badge: null,
                  onTap: null,
                ),
              ),
            ),
          ),
          childWhenDragging: build(ghost: true),
          child: build(hovered: candidate.isNotEmpty),
        ),
      )),
    );
  }
}

/// Keeps name plates a sensible width in rows with only one to three players.
Widget _capped(Widget child) => Center(
      child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 104), child: child),
    );

/// One player on a pitch: kit, name plate and a label line.
class PitchSlot extends StatelessWidget {
  const PitchSlot({
    this.onBench = false,
    super.key,
    required this.shirtTeam,
    required this.goalkeeper,
    required this.name,
    required this.top,
    required this.bottom,
    required this.bottomColor,
    required this.captain,
    required this.vice,
    required this.selected,
    required this.highlighted,
    required this.dimmed,
    required this.flagged,
    required this.chance,
    required this.badge,
    required this.onTap,
  });

  final String shirtTeam;
  final bool goalkeeper;
  final String name;
  final String top;
  final String bottom;
  final Color? bottomColor;
  final bool onBench;
  final bool captain;
  final bool vice;
  final bool selected;
  final bool highlighted;
  final bool dimmed;
  final bool flagged;
  final int? chance;
  final Widget? badge;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final shirt = width < 360 ? 34.0 : 40.0;
    return Opacity(
      opacity: dimmed ? 0.35 : 1,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 1),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: selected
                ? c.highlight.withValues(alpha: 0.55)
                : highlighted
                    ? c.highlight.withValues(alpha: 0.22)
                    : Colors.transparent,
            border: selected
                ? Border.all(color: c.ink, width: 2)
                : highlighted
                    ? Border.all(color: c.highlight, width: 2)
                    : null,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Shirt(teamShort: shirtTeam, goalkeeper: goalkeeper, size: shirt),
              if (captain || vice)
                Positioned(
                  right: -6,
                  top: -2,
                  child: Container(
                    width: 17,
                    height: 17,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: captain ? c.highlight : Colors.white,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: const Color(0xFF0B0B12), width: 1.6),
                    ),
                    child: Text(captain ? 'C' : 'V',
                        style: const TextStyle(
                            fontFamily: AppFonts.display,
                            fontSize: 9.5,
                            color: Color(0xFF0B0B12))),
                  ),
                ),
              if (flagged)
                Positioned(
                  left: -5,
                  top: -2,
                  child: Container(
                    width: 15,
                    height: 15,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: (chance ?? 0) >= 50 ? c.warning : c.danger,
                      shape: BoxShape.circle,
                    ),
                    child: const Text('!',
                        style: TextStyle(
                            fontSize: 10, fontWeight: FontWeight.w900, color: Colors.white)),
                  ),
                ),
              if (badge != null) Positioned(left: -6, bottom: -2, child: badge!),
            ]),
            const SizedBox(height: 2),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(5)),
                border: Border(
                  top: BorderSide(color: Color(0xFF0B0B12), width: 1.5),
                  left: BorderSide(color: Color(0xFF0B0B12), width: 1.5),
                  right: BorderSide(color: Color(0xFF0B0B12), width: 1.5),
                ),
              ),
              child: Text(name.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF0B0B12))),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1.5),
              decoration: BoxDecoration(
                color: bottomColor ?? const Color(0xFF0B0B12),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(5)),
                border: Border.all(color: const Color(0xFF0B0B12), width: 1.5),
              ),
              child: Text(bottom,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: bottomColor == null
                          ? Colors.white
                          : AppTheme.onColor(bottomColor!))),
            ),
            if (top.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Text(top,
                    maxLines: 1,
                    style: TextStyle(
                        fontSize: 9.5,
                        color: onBench ? AppColors.of(context).muted : Colors.white,
                        fontWeight: FontWeight.w600)),
              ),
          ]),
        ),
      ),
    );
  }
}

/// A bordered pitch frame holding arbitrary rows of slots, used for the
/// 15-player transfers view (2 GK, 5 DEF, 5 MID, 3 FWD).
class SquadPitch extends StatelessWidget {
  const SquadPitch({super.key, required this.rows});
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      margin: EdgeInsets.only(right: Gap.shadow.dx, bottom: Gap.shadow.dy),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Gap.radius),
        border: Border.all(color: c.ink, width: Gap.stroke),
        boxShadow: [BoxShadow(color: c.shadow, offset: Gap.shadow, blurRadius: 0)],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(Gap.radius - Gap.stroke),
        child: CustomPaint(
          painter: _PitchPainter(c.pitchTop, c.pitchBottom, c.pitchLine),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.m, horizontal: 2),
            child: Column(children: [
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final w in r) Expanded(child: _capped(w))],
                  ),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Empty pitch slot left by a player who has been removed in the
/// transfers planner. Tapping it opens the replacement picker.
class EmptyPitchSlot extends StatelessWidget {
  const EmptyPitchSlot({super.key, required this.position, required this.outName, this.onTap});
  final String position;
  final String outName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final shirt = width < 360 ? 34.0 : 40.0;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 1),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: shirt,
            height: shirt,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: c.highlight,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF0B0B12), width: 2),
              boxShadow: const [
                BoxShadow(color: Color(0xFF0B0B12), offset: Offset(1.5, 2), blurRadius: 0)
              ],
            ),
            child: Icon(Icons.add_rounded, color: c.onHighlight, size: shirt * 0.62),
          ),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: const Color(0xFF0B0B12), width: 1.5),
            ),
            child: Text('ADD $position',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 9.5, fontWeight: FontWeight.w900, color: Color(0xFF0B0B12))),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Text('out: $outName',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 9, color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ]),
      ),
    );
  }
}

class _PitchPainter extends CustomPainter {
  _PitchPainter(this.top, this.bottom, this.line);
  final Color top;
  final Color bottom;
  final Color line;

  @override
  void paint(Canvas canvas, Size s) {
    final rect = Offset.zero & s;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(rect));
    // Mowing stripes
    final stripe = Paint()..color = Colors.white.withValues(alpha: 0.035);
    const bands = 8;
    for (var i = 0; i < bands; i += 2) {
      canvas.drawRect(
          Rect.fromLTWH(0, s.height * i / bands, s.width, s.height / bands), stripe);
    }
    final p = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final m = 8.0;
    canvas.drawRect(Rect.fromLTWH(m, m, s.width - 2 * m, s.height - 2 * m), p);
    // Penalty box at top (own goal) and halfway arc at the bottom
    final boxW = s.width * 0.5;
    canvas.drawRect(Rect.fromLTWH((s.width - boxW) / 2, m, boxW, s.height * 0.14), p);
    final sixW = s.width * 0.24;
    canvas.drawRect(Rect.fromLTWH((s.width - sixW) / 2, m, sixW, s.height * 0.055), p);
    canvas.drawArc(
        Rect.fromCircle(center: Offset(s.width / 2, s.height - m), radius: s.width * 0.14),
        3.1416,
        3.1416,
        false,
        p);
  }

  @override
  bool shouldRepaint(covariant _PitchPainter old) =>
      old.top != top || old.bottom != bottom || old.line != line;
}
