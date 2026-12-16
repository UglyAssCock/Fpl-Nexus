import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Heavy display text drawn with a solid fill and an ink outline, optionally
/// with a hard offset drop shadow (the "comic sticker" headline look).
class StrokeText extends StatelessWidget {
  const StrokeText(
    this.text, {
    super.key,
    this.size = 28,
    this.fill,
    this.stroke,
    this.strokeWidth,
    this.shadow = true,
    this.maxLines = 1,
    this.textAlign,
    this.letterSpacing = 0.2,
  });

  final String text;
  final double size;
  final Color? fill;
  final Color? stroke;
  final double? strokeWidth;
  final bool shadow;
  final int maxLines;
  final TextAlign? textAlign;
  final double letterSpacing;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final sw = strokeWidth ?? math.max(2.5, size / 9);
    final base = TextStyle(
      fontFamily: AppFonts.display,
      fontSize: size,
      height: 1.02,
      letterSpacing: letterSpacing,
    );
    Widget layer(TextStyle style) => Text(text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        softWrap: maxLines > 1,
        textAlign: textAlign,
        style: style);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeJoin = StrokeJoin.round
      ..color = stroke ?? c.ink;
    return Semantics(
      label: text,
      excludeSemantics: true,
      child: Stack(children: [
        if (shadow)
          Transform.translate(
            offset: Offset(size / 14, size / 11),
            child: layer(base.copyWith(foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = sw
              ..strokeJoin = StrokeJoin.round
              ..color = stroke ?? c.ink)),
          ),
        layer(base.copyWith(foreground: outline)),
        layer(base.copyWith(color: fill ?? Colors.white)),
      ]),
    );
  }
}

/// Small tilted label in the highlight colour with an ink border.
class Sticker extends StatelessWidget {
  const Sticker(
    this.text, {
    super.key,
    this.icon,
    this.iconAfter,
    this.tilt = -0.035,
    this.color,
    this.textColor,
    this.size = 12,
    this.padding,
    this.shadow = true,
  });

  final String text;
  final IconData? icon;
  final IconData? iconAfter;
  final double tilt;
  final Color? color;
  final Color? textColor;
  final double size;
  final EdgeInsetsGeometry? padding;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final fg = textColor ?? c.onHighlight;
    return Transform.rotate(
      angle: tilt,
      child: Container(
        padding: padding ?? EdgeInsets.symmetric(horizontal: size * 0.7, vertical: size * 0.3),
        decoration: BoxDecoration(
          color: color ?? c.highlight,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: c.ink, width: 2),
          boxShadow: shadow
              ? [BoxShadow(color: c.ink, offset: const Offset(2, 2.5), blurRadius: 0)]
              : null,
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[
            Icon(icon, size: size + 1, color: fg),
            SizedBox(width: size * 0.3),
          ],
          Flexible(
            child: Text(text.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontFamily: AppFonts.display,
                    fontSize: size,
                    color: fg,
                    letterSpacing: 0.3,
                    height: 1.15)),
          ),
          if (iconAfter != null) ...[
            SizedBox(width: size * 0.3),
            Icon(iconAfter, size: size + 1, color: fg),
          ],
        ]),
      ),
    );
  }
}

/// A tilted strip of tape with star-separated words. Each word can be tapped.
class TapeBanner extends StatelessWidget {
  const TapeBanner({super.key, required this.items, this.tilt = -0.025});

  /// Label → action. A null action renders the word without a tap target.
  final List<(String, VoidCallback?)> items;
  final double tilt;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final style = TextStyle(
        fontFamily: AppFonts.display, fontSize: 13.5, color: c.onHighlight, letterSpacing: 0.4);
    Widget star() => Icon(Icons.star_rounded, size: 16, color: c.onHighlight);
    final children = <Widget>[star()];
    for (final (label, onTap) in items) {
      children
        ..add(InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            child: Text(label.toUpperCase(), style: style),
          ),
        ))
        ..add(star());
    }
    // Slightly wider than the screen so the tilted ends bleed off the edges.
    return SizedBox(
      height: 42,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned(
        left: -14,
        right: -14,
        top: 3,
        child: Transform.rotate(
      angle: tilt,
      child: Container(
        decoration: BoxDecoration(
          color: c.highlight,
          border: Border.symmetric(horizontal: BorderSide(color: c.ink, width: Gap.stroke)),
          boxShadow: [BoxShadow(color: c.ink, offset: const Offset(0, 3), blurRadius: 0)],
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(children: children),
        ),
      ),
        ),
        ),
      ]),
    );
  }
}

/// Chunky call-to-action: highlight fill, ink border, hard shadow that
/// collapses while pressed.
class PopButton extends StatefulWidget {
  const PopButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon = Icons.arrow_forward_rounded,
    this.color,
    this.textColor,
    this.dense = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? color;
  final Color? textColor;
  final bool dense;
  final bool expand;

  @override
  State<PopButton> createState() => _PopButtonState();
}

class _PopButtonState extends State<PopButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final enabled = widget.onPressed != null;
    final bg = enabled ? (widget.color ?? c.highlight) : c.cardBorder.withValues(alpha: 0.25);
    final fg = widget.textColor ?? c.onHighlight;
    const shadow = Offset(3, 3);
    final pressed = _down && enabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      excludeSemantics: true,
      child: GestureDetector(
        onTapDown: enabled ? (_) => setState(() => _down = true) : null,
        onTapCancel: () => setState(() => _down = false),
        onTapUp: enabled ? (_) => setState(() => _down = false) : null,
        onTap: widget.onPressed,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 80),
          transform: Matrix4.translationValues(pressed ? shadow.dx : 0, pressed ? shadow.dy : 0, 0),
          margin: const EdgeInsets.only(right: 3, bottom: 3),
          padding: EdgeInsets.symmetric(
              horizontal: widget.dense ? 12 : 18, vertical: widget.dense ? 8 : 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.ink, width: Gap.stroke),
            boxShadow: pressed
                ? null
                : [BoxShadow(color: c.ink, offset: shadow, blurRadius: 0)],
          ),
          child: Row(
            mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(widget.label.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontFamily: AppFonts.display,
                        fontSize: widget.dense ? 12.5 : 14.5,
                        color: enabled ? fg : c.muted,
                        letterSpacing: 0.3)),
              ),
              if (widget.icon != null) ...[
                const SizedBox(width: 6),
                Icon(widget.icon, size: widget.dense ? 16 : 19, color: enabled ? fg : c.muted),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Faint square grid painted over a coloured band.
class GridPatternPainter extends CustomPainter {
  GridPatternPainter({required this.color, this.step = 22});
  final Color color;
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (double x = 0; x <= size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), p);
    }
    for (double y = 0; y <= size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
    }
  }

  @override
  bool shouldRepaint(GridPatternPainter old) => old.color != color || old.step != step;
}

/// Small sparkle glyph cluster used next to avatars.
class Sparkles extends StatelessWidget {
  const Sparkles({super.key, this.color, this.size = 14});
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final col = color ?? AppColors.of(context).highlight;
    return SizedBox(
      width: size * 1.6,
      height: size * 1.6,
      child: Stack(children: [
        Positioned(right: 0, top: 0, child: Icon(Icons.auto_awesome, size: size, color: col)),
        Positioned(
            left: 0, bottom: 0, child: Icon(Icons.auto_awesome, size: size * 0.6, color: col)),
      ]),
    );
  }
}
