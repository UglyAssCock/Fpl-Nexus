import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The app mark (matches the launcher icon): a lime football sticker with a
/// hard ink outline and shadow and the "FFL" wordmark across it.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return SizedBox(
      width: size * 1.06,
      height: size * 1.08,
      child: CustomPaint(painter: BrandPainter(c.highlight, c.ink)),
    );
  }
}

class BrandPainter extends CustomPainter {
  BrandPainter(this.color, this.ink);
  final Color color;
  final Color ink;

  @override
  void paint(Canvas canvas, Size box) {
    final d = math.min(box.width / 1.06, box.height / 1.08);
    final r = d / 2;
    final c = Offset(r, r);
    final stroke = math.max(1.2, d * 0.045);
    canvas.drawCircle(c + Offset(d * 0.04, d * 0.06), r - stroke / 2, Paint()..color = ink);
    canvas.drawCircle(c, r - stroke / 2, Paint()..color = color);
    canvas.drawCircle(
        c,
        r - stroke / 2,
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);

    // Pentagon patch: reads as a football at any size.
    final pr = d * 0.12;
    final pc = c + Offset(0, -d * 0.25);
    final pent = Path();
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * 2 * math.pi / 5;
      final p = pc + Offset(math.cos(a), math.sin(a)) * pr;
      i == 0 ? pent.moveTo(p.dx, p.dy) : pent.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(pent..close(), Paint()..color = ink);

    if (d < 22) return;
    final style = TextStyle(
      fontFamily: AppFonts.display,
      fontSize: d * 0.36,
      height: 1,
      letterSpacing: 0.3,
    );
    TextPainter layer(Paint p) => TextPainter(
          text: TextSpan(text: 'FFL', style: style.copyWith(foreground: p)),
          textDirection: TextDirection.ltr,
        )..layout();
    final outline = layer(Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = d * 0.05
      ..strokeJoin = StrokeJoin.round);
    final fill = layer(Paint()..color = Colors.white);
    final o = c + Offset(-fill.width / 2, -fill.height / 2 + d * 0.04);
    outline.paint(canvas, o + Offset(d * 0.02, d * 0.03));
    outline.paint(canvas, o);
    fill.paint(canvas, o);
  }

  @override
  bool shouldRepaint(covariant BrandPainter old) => old.color != color || old.ink != ink;
}
