import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'official_images.dart';
import 'team_style.dart';

/// Player shirt. Shows the club's official current-season kit when official
/// images are enabled, otherwise (and while loading / offline) an original
/// vector shirt in the club's colours.
class Shirt extends ConsumerWidget {
  const Shirt({super.key, required this.teamShort, this.goalkeeper = false, this.size = 44});
  final String teamShort;
  final bool goalkeeper;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawn = DrawnShirt(teamShort: teamShort, goalkeeper: goalkeeper, size: size);
    final code = ref.watch(officialImagesEnabledProvider)
        ? ref.watch(teamCodesProvider)[teamShort]
        : null;
    if (code == null) return drawn;
    return NetImage(
      urls: [OfficialImages.kit(code, goalkeeper: goalkeeper, width: size > 48 ? 220 : 110)],
      fallback: drawn,
      width: size,
      height: size,
    );
  }
}

/// Original vector shirt drawn in the club's colours.
class DrawnShirt extends StatelessWidget {
  const DrawnShirt({super.key, required this.teamShort, this.goalkeeper = false, this.size = 44});
  final String teamShort;
  final bool goalkeeper;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = goalkeeper ? TeamStyle.goalkeeper : TeamStyle.of(teamShort);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _ShirtPainter(style.primary, style.secondary)),
    );
  }
}

class _ShirtPainter extends CustomPainter {
  _ShirtPainter(this.body, this.trim);
  final Color body;
  final Color trim;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final path = Path()
      ..moveTo(w * 0.32, h * 0.06)
      ..quadraticBezierTo(w * 0.5, h * 0.18, w * 0.68, h * 0.06)
      ..lineTo(w * 0.96, h * 0.22)
      ..lineTo(w * 0.86, h * 0.44)
      ..lineTo(w * 0.76, h * 0.39)
      ..lineTo(w * 0.76, h * 0.94)
      ..quadraticBezierTo(w * 0.5, h * 0.99, w * 0.24, h * 0.94)
      ..lineTo(w * 0.24, h * 0.39)
      ..lineTo(w * 0.14, h * 0.44)
      ..lineTo(w * 0.04, h * 0.22)
      ..close();

    canvas.drawShadow(path, Colors.black, 2, false);
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color.lerp(body, Colors.white, 0.12)!, body],
      ).createShader(Offset.zero & s);
    canvas.drawPath(path, fill);

    // Collar and sleeve trims
    final trimPaint = Paint()
      ..color = trim
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.34, h * 0.08)
          ..quadraticBezierTo(w * 0.5, h * 0.2, w * 0.66, h * 0.08),
        trimPaint);
    canvas.drawLine(Offset(w * 0.88, h * 0.40), Offset(w * 0.94, h * 0.27), trimPaint);
    canvas.drawLine(Offset(w * 0.12, h * 0.40), Offset(w * 0.06, h * 0.27), trimPaint);

    final outline = Paint()
      ..color = Colors.black.withValues(alpha: 0.25)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawPath(path, outline);
  }

  @override
  bool shouldRepaint(covariant _ShirtPainter old) => old.body != body || old.trim != trim;
}
