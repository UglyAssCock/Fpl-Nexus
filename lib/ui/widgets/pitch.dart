import 'package:material_ui/material_ui.dart';

import '../../data/models/bootstrap.dart';
import '../../data/models/picks.dart';
import '../theme/app_theme.dart';
import 'shirt.dart';

typedef PickLabel = ({String top, String bottom, Color? bottomColor});

/// Football pitch with the starting XI by position and the bench beneath.
class PitchView extends StatelessWidget {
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

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final starters = picks.where((p) => p.isStarter).toList();
    final bench = picks.where((p) => p.isBench).toList()
      ..sort((a, b) => a.position.compareTo(b.position));
    List<Pick> row(int pos) =>
        starters.where((p) => bootstrap.player(p.element)?.positionId == pos).toList();

    return Column(children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(Gap.radius),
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
      const SizedBox(height: Gap.s),
      Container(
        padding: const EdgeInsets.symmetric(vertical: Gap.s, horizontal: Gap.xs),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(Gap.radius),
        ),
        child: Column(children: [
          Text('BENCH',
              style: TextStyle(
                  fontSize: 10.5, fontWeight: FontWeight.w800, color: c.muted, letterSpacing: 1)),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [for (final p in bench) _slot(context, p, onBench: true)],
          ),
        ]),
      ),
    ]);
  }

  Widget _slot(BuildContext context, Pick p, {bool onBench = false}) {
    final player = bootstrap.player(p.element);
    final l = label(p, player);
    return Expanded(
      child: _PlayerSlot(
        key: ValueKey('slot_${p.element}'),
        shirtTeam: bootstrap.teamShort(player?.teamId ?? 0),
        goalkeeper: player?.positionId == 1,
        name: player?.webName ?? '#${p.element}',
        bottom: l.bottom,
        bottomColor: l.bottomColor,
        top: l.top,
        onBench: onBench,
        captain: p.isCaptain,
        vice: p.isViceCaptain,
        selected: selected == p.element,
        highlighted: highlighted.contains(p.element),
        dimmed: dimmed.contains(p.element),
        flagged: player?.isFlagged ?? false,
        chance: player?.chanceNextRound,
        badge: badges?.call(p),
        onTap: onTap == null ? null : () => onTap!(p),
      ),
    );
  }
}

class _PlayerSlot extends StatelessWidget {
  const _PlayerSlot({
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
    final scheme = Theme.of(context).colorScheme;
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
                ? scheme.primary.withValues(alpha: 0.35)
                : highlighted
                    ? Colors.white.withValues(alpha: 0.18)
                    : Colors.transparent,
            border: highlighted ? Border.all(color: Colors.white70, width: 1.4) : null,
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
                      color: captain ? scheme.primary : Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.black26),
                    ),
                    child: Text(captain ? 'C' : 'V',
                        style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            color: captain ? scheme.onPrimary : Colors.black87)),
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
                color: Color(0xF2FFFFFF),
                borderRadius: BorderRadius.vertical(top: Radius.circular(5)),
              ),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 10.5, fontWeight: FontWeight.w800, color: Color(0xFF0E1620))),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1.5),
              decoration: BoxDecoration(
                color: bottomColor ?? const Color(0xE6101820),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(5)),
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
