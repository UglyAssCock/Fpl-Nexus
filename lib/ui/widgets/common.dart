import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../theme/app_theme.dart';
import 'official_images.dart';
import 'team_style.dart';

/// Outlined "sticker" card with a hard offset shadow, used across the app.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(Gap.l),
    this.onTap,
    this.color,
    this.borderColor,
    this.shadow = true,
    this.radius = Gap.radius,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final Color? borderColor;
  final bool shadow;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final r = BorderRadius.circular(radius);
    // Translucent tints are composited onto the card colour so the hard
    // shadow underneath never shows through.
    final fill = color == null
        ? c.card
        : color!.a < 1
            ? Color.alphaBlend(color!, c.card)
            : color!;
    return Container(
      margin: shadow ? EdgeInsets.only(right: Gap.shadow.dx, bottom: Gap.shadow.dy) : null,
      decoration: BoxDecoration(
        color: fill,
        borderRadius: r,
        border: Border.all(color: borderColor ?? c.ink, width: Gap.stroke),
        boxShadow: shadow
            ? [BoxShadow(color: c.shadow, offset: Gap.shadow, blurRadius: 0)]
            : null,
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: r,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction, this.subtitle});
  final String title;
  final String? subtitle;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.xs, Gap.xl, Gap.xs, Gap.s),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title.toUpperCase(),
                    style: t.titleLarge?.copyWith(fontSize: 18, letterSpacing: 0.1)),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(subtitle!,
                        style: t.bodySmall?.copyWith(
                            color: AppColors.of(context).muted, fontWeight: FontWeight.w600)),
                  ),
              ],
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!.toUpperCase())),
        ],
      ),
    );
  }
}

/// Compact label/value tile.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.icon,
    this.valueColor,
    this.calculated = false,
  });

  final String label;
  final String value;
  final String? caption;
  final IconData? icon;
  final Color? valueColor;

  /// Marks values computed by the app rather than provided by FPL.
  final bool calculated;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: c.muted),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(label.toUpperCase(),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.labelSmall?.copyWith(fontWeight: FontWeight.w900, letterSpacing: 0.3)),
          ),
          if (calculated) ...[
            const SizedBox(width: 3),
            const CalcMark(),
          ],
        ]),
        const SizedBox(height: 4),
        // Keep a gap to the next tile even when the value is scaled to fit.
        Padding(
          padding: const EdgeInsetsDirectional.only(end: Gap.s),
          child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: t.headlineSmall?.copyWith(color: valueColor, height: 1.1)),
          ),
        ),
        if (caption != null)
          Text(caption!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: t.bodySmall?.copyWith(color: c.muted)),
      ],
    );
  }
}

/// Small "calc" superscript marking app-calculated (non-official) values.
class CalcMark extends StatelessWidget {
  const CalcMark({super.key});
  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Tooltip(
      message: 'Calculated by this app — not an official FPL figure',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: c.warning.withValues(alpha: 0.16),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text('calc',
            style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.w800, color: c.warning)),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, this.color, this.textColor, this.icon, this.dense = false});
  final String text;
  final Color? color;
  final Color? textColor;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final bg = color ?? c.highlight;
    final fg = textColor ?? c.onHighlight;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: dense ? 6 : 9, vertical: dense ? 2 : 3.5),
      decoration: BoxDecoration(
        color: Color.alphaBlend(bg, c.card),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: c.ink, width: 1.5),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: dense ? 11 : 13, color: fg),
          const SizedBox(width: 3),
        ],
        Text(text,
            style: TextStyle(
                fontSize: dense ? 10.5 : 12, fontWeight: FontWeight.w900, color: fg)),
      ]),
    );
  }
}

/// Club abbreviation badge in neutral club colours (no logos).
/// Club crest. Official badge when official images are enabled; otherwise
/// (and while loading / offline) a drawn roundel in the club's colours.
class TeamBadge extends ConsumerWidget {
  const TeamBadge(this.shortName, {super.key, this.size = 28});
  final String shortName;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drawn = DrawnBadge(shortName, size: size);
    final code = ref.watch(officialImagesEnabledProvider)
        ? ref.watch(teamCodesProvider)[shortName]
        : null;
    if (code == null) return drawn;
    return NetImage(
      urls: [OfficialImages.badge(code, large: size > 34)],
      fallback: drawn,
      width: size,
      height: size,
    );
  }
}

class DrawnBadge extends StatelessWidget {
  const DrawnBadge(this.shortName, {super.key, this.size = 28});
  final String shortName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = TeamStyle.of(shortName);
    final light = s.primary.computeLuminance() > 0.7;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [s.primary, Color.lerp(s.primary, s.secondary, 0.35)!],
        ),
        border: Border.all(
            color: light ? s.secondary.withValues(alpha: 0.8) : AppColors.of(context).ink,
            width: size > 30 ? 2 : 1.4),
      ),
      child: Text(
        shortName,
        style: TextStyle(
          fontSize: size * 0.30,
          fontWeight: FontWeight.w900,
          color: AppTheme.onColor(s.primary),
          letterSpacing: -0.2,
        ),
      ),
    );
  }
}

/// Fixture difficulty chip, e.g. "LIV (H)" coloured by official FDR.
class FdrChip extends StatelessWidget {
  const FdrChip({
    super.key,
    required this.label,
    required this.difficulty,
    this.width,
    this.dense = false,
  });

  final String label;
  final int difficulty;
  final double? width;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: width,
      padding: EdgeInsets.symmetric(horizontal: 6, vertical: dense ? 3 : 5),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.fdrColor(difficulty),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: c.ink, width: 1.4),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.clip,
        style: TextStyle(
          color: c.fdrTextColor(difficulty),
          fontSize: dense ? 10 : 11.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class RankChange extends StatelessWidget {
  const RankChange(this.change, {super.key, this.size = 16});

  /// Positive = moved up.
  final int change;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    if (change == 0) {
      return Icon(Icons.remove_rounded, size: size, color: c.muted);
    }
    final up = change > 0;
    return Icon(
      up ? Icons.arrow_drop_up_rounded : Icons.arrow_drop_down_rounded,
      size: size + 8,
      color: up ? c.success : c.danger,
    );
  }
}

/// Initials avatar generated from a name.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar(this.initials, {super.key, this.size = 44, this.seed});
  final String initials;
  final double size;
  final String? seed;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: c.highlight,
        border: Border.all(color: c.ink, width: size > 40 ? Gap.stroke : 1.8),
        boxShadow: size > 40
            ? [BoxShadow(color: c.ink, offset: const Offset(2, 3), blurRadius: 0)]
            : null,
      ),
      child: Text(initials,
          style: TextStyle(
              fontFamily: AppFonts.display,
              color: c.onHighlight,
              fontSize: size * 0.36)),
    );
  }
}

/// Shows how fresh the data is, and flags cached/offline data clearly.
class FreshnessBadge extends StatelessWidget {
  const FreshnessBadge({super.key, required this.fetchedAt, this.offline = false});
  final DateTime fetchedAt;
  final bool offline;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final color = offline ? c.warning : c.muted;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(offline ? Icons.cloud_off_rounded : Icons.schedule_rounded, size: 13, color: color),
      const SizedBox(width: 4),
      Text(
        offline
            ? 'Offline · cached ${Fmt.ago(fetchedAt)}'
            : 'Updated ${Fmt.ago(fetchedAt)}',
        style: TextStyle(fontSize: 11.5, color: color, fontWeight: FontWeight.w600),
      ),
    ]);
  }
}

class OfflineBanner extends StatelessWidget {
  const OfflineBanner({super.key, required this.fetchedAt});
  final DateTime fetchedAt;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: Gap.m),
      padding: const EdgeInsets.symmetric(horizontal: Gap.m, vertical: Gap.s),
      decoration: BoxDecoration(
        color: c.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(Gap.radiusS),
        border: Border.all(color: c.warning.withValues(alpha: 0.4)),
      ),
      child: Row(children: [
        Icon(Icons.cloud_off_rounded, size: 18, color: c.warning),
        const SizedBox(width: Gap.s),
        Expanded(
          child: Text(
            'Showing saved data from ${Fmt.dateTime(fetchedAt)} — FPL could not be reached.',
            style: TextStyle(fontSize: 12.5, color: c.warning, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

/// Legend explaining official vs calculated figures.
class DataSourceNote extends StatelessWidget {
  const DataSourceNote({super.key, this.text});
  final String? text;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.s),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const CalcMark(),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text ??
                'Values marked “calc” are calculated by this app from official FPL data and are not official FPL statistics.',
            style: TextStyle(fontSize: 11.5, color: c.muted),
          ),
        ),
      ]),
    );
  }
}
