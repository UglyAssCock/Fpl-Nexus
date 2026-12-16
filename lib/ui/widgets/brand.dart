import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Original Nexus XI mark: a hexagonal "nexus" node with an XI formation
/// pattern, drawn in the current accent colour.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: BrandPainter(p, AppTheme.onColor(p))),
    );
  }
}

class BrandPainter extends CustomPainter {
  BrandPainter(this.color, this.fg);
  final Color color;
  final Color fg;

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2, s.height / 2);
    final r = s.width / 2;
    final hex = Path();
    for (var i = 0; i < 6; i++) {
      final a = math.pi / 6 + i * math.pi / 3;
      final pt = c + Offset(math.cos(a), math.sin(a)) * r * 0.98;
      i == 0 ? hex.moveTo(pt.dx, pt.dy) : hex.lineTo(pt.dx, pt.dy);
    }
    hex.close();
    canvas.drawPath(
      hex,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.18)!, Color.lerp(color, Colors.black, 0.25)!],
        ).createShader(Offset.zero & s),
    );

    // Formation nodes (1-4-3-3 abstract) connected like a network.
    final nodes = <Offset>[
      c + Offset(0, r * 0.52),
      c + Offset(-r * 0.42, r * 0.18),
      c + Offset(r * 0.42, r * 0.18),
      c + Offset(0, -r * 0.05),
      c + Offset(-r * 0.32, -r * 0.42),
      c + Offset(r * 0.32, -r * 0.42),
    ];
    final line = Paint()
      ..color = fg.withValues(alpha: 0.55)
      ..strokeWidth = math.max(1, s.width * 0.035)
      ..strokeCap = StrokeCap.round;
    const links = [
      [0, 1], [0, 2], [1, 3], [2, 3], [3, 4], [3, 5], [1, 4], [2, 5]
    ];
    for (final l in links) {
      canvas.drawLine(nodes[l[0]], nodes[l[1]], line);
    }
    final dot = Paint()..color = fg;
    for (final n in nodes) {
      canvas.drawCircle(n, s.width * 0.065, dot);
    }
  }

  @override
  bool shouldRepaint(covariant BrandPainter old) => old.color != color;
}
