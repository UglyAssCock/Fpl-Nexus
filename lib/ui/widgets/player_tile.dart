import 'package:material_ui/material_ui.dart';

import '../../core/utils/format.dart';
import '../../data/models/bootstrap.dart';
import '../../data/models/fixture.dart';
import '../../domain/fixture_difficulty.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'official_images.dart';
import 'shirt.dart';
import 'team_style.dart';

/// Standard player row: shirt, name, club/position/price, optional next
/// fixtures and a trailing metric.
class PlayerTile extends StatelessWidget {
  const PlayerTile({
    super.key,
    required this.player,
    required this.bootstrap,
    this.trailing,
    this.trailingLabel,
    this.onTap,
    this.fixtures,
    this.selected = false,
    this.leadingOverride,
    this.subtitleExtra,
  });

  final Player player;
  final Bootstrap bootstrap;
  final String? trailing;
  final String? trailingLabel;
  final VoidCallback? onTap;

  /// When provided, the next three fixtures are shown.
  final List<Fixture>? fixtures;
  final bool selected;
  final Widget? leadingOverride;
  final String? subtitleExtra;

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final scheme = Theme.of(context).colorScheme;
    final team = bootstrap.teamShort(player.teamId);
    final next = fixtures == null
        ? const <TeamFixtureCell>[]
        : FixtureDifficulty(bootstrap, fixtures!).upcomingForTeam(player.teamId, limit: 3);
    return Material(
      color: selected ? scheme.primary.withValues(alpha: 0.1) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.l, vertical: 10),
          child: Row(children: [
            leadingOverride ??
                PlayerPhoto(
                  playerCode: player.code,
                  tint: TeamStyle.of(team).primary,
                  size: 40,
                  fallback: Shirt(teamShort: team, goalkeeper: player.positionId == 1, size: 34),
                ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(player.webName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  ),
                  if (player.isFlagged) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.warning_amber_rounded,
                        size: 15,
                        color: (player.chanceNextRound ?? 0) >= 50 ? c.warning : c.danger),
                  ],
                ]),
                const SizedBox(height: 2),
                Text(
                  '$team · ${bootstrap.positionShort(player.positionId)} · ${Fmt.price(player.nowCost)}'
                  '${subtitleExtra == null ? '' : ' · $subtitleExtra'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: c.muted, fontSize: 12.5),
                ),
                if (next.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  // Clip rather than overflow on narrow screens.
                  ClipRect(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: Row(children: [
                        for (final f in next)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: FdrChip(
                              label: '${bootstrap.teamShort(f.opponent)}${f.isHome ? ' H' : ' A'}',
                              difficulty: f.difficulty,
                              dense: true,
                            ),
                          ),
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
            if (trailing != null)
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(trailing!,
                    style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16)),
                if (trailingLabel != null)
                  Text(trailingLabel!, style: TextStyle(fontSize: 11, color: c.muted)),
              ]),
          ]),
        ),
      ),
    );
  }
}
