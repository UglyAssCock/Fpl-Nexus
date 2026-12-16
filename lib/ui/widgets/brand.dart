import 'package:material_ui/material_ui.dart';

/// The app mark: the same artwork as the launcher icon (shield, trophy and
/// football on the blue grid), drawn as a rounded tile.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 40});
  final double size;

  static const asset = 'assets/branding/logo.png';

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.22),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'App logo',
        errorBuilder: (_, _, _) =>
            SizedBox(width: size, height: size, child: const ColoredBox(color: Color(0xFF1D4CD5))),
      ),
    );
  }
}
