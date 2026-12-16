import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../state/data_providers.dart';
import '../../state/settings.dart';

/// Image locations used by the official Fantasy Premier League website.
///
/// Every URL is built from codes the FPL API itself returns
/// (`teams[].code`, `elements[].code`), so the images always match the
/// season the API is serving (badges, kits and photos for 2026/27 while the
/// 2026/27 game is live). Nothing is bundled in the app: images are fetched
/// on demand, cached on the device, and replaced by drawn placeholders when
/// they are unavailable or turned off in Settings.
abstract final class OfficialImages {
  static const _res = 'https://resources.premierleague.com/premierleague';
  static const _fpl = 'https://fantasy.premierleague.com/dist/img/shirts/standard';

  /// Club crest. Sizes served: 70 and 100 px.
  static String badge(int teamCode, {bool large = false}) =>
      '$_res/badges/${large ? 100 : 70}/t$teamCode.png';

  /// Current-season shirt. Goalkeepers have their own kit (`_1`).
  /// Widths served: 66, 110 and 220 px.
  static String kit(int teamCode, {bool goalkeeper = false, int width = 110}) =>
      '$_fpl/shirt_$teamCode${goalkeeper ? '_1' : ''}-$width.webp';

  /// Player head shots, newest library first. Players added this season are
  /// only in the newer library; long-standing ones are in both.
  static List<String> photos(int playerCode) => [
        '${_res}25/photos/players/110x140/$playerCode.png',
        '$_res/photos/players/110x140/p$playerCode.png',
      ];
}

/// Whether official images should be loaded (Settings → Official images).
final officialImagesEnabledProvider =
    Provider<bool>((ref) => ref.watch(settingsProvider.select((s) => s.officialImages)));

/// Club short name (e.g. `ARS`) → official team code, from bootstrap data.
final teamCodesProvider = Provider<Map<String, int>>((ref) {
  final b = ref.watch(bootstrapProvider).value?.data;
  if (b == null) return const {};
  return {for (final t in b.teams) t.shortName: t.code};
});

/// Network image with an ordered list of sources and a widget shown while
/// loading and when every source fails (offline, missing photo, …).
class NetImage extends StatelessWidget {
  const NetImage({
    super.key,
    required this.urls,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
    this.alignment = Alignment.center,
  });

  final List<String> urls;
  final Widget fallback;
  final double? width;
  final double? height;
  final BoxFit fit;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    if (urls.isEmpty) return fallback;
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    return CachedNetworkImage(
      imageUrl: urls.first,
      width: width,
      height: height,
      fit: fit,
      alignment: alignment,
      memCacheWidth: width == null ? null : (width! * dpr).round(),
      fadeInDuration: const Duration(milliseconds: 150),
      fadeOutDuration: Duration.zero,
      placeholder: (_, _) => fallback,
      errorWidget: (_, _, _) => urls.length > 1
          ? NetImage(
              urls: urls.sublist(1),
              fallback: fallback,
              width: width,
              height: height,
              fit: fit,
              alignment: alignment,
            )
          : fallback,
    );
  }
}

/// Player head shot on a soft club-coloured backdrop. Falls back to the
/// club kit (or a drawn shirt) when no photo is available.
class PlayerPhoto extends ConsumerWidget {
  const PlayerPhoto({
    super.key,
    required this.playerCode,
    required this.fallback,
    this.tint,
    this.size = 40,
    this.radius,
  });

  final int playerCode;
  final Widget fallback;
  final Color? tint;
  final double size;
  final double? radius;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(officialImagesEnabledProvider) || playerCode <= 0) return fallback;
    final base = tint ?? Theme.of(context).colorScheme.primary;
    final fallbackBox = Center(child: fallback);
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius ?? size * 0.28),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [base.withValues(alpha: 0.10), base.withValues(alpha: 0.32)],
          ),
        ),
        child: NetImage(
          urls: OfficialImages.photos(playerCode),
          fallback: fallbackBox,
          width: size,
          height: size,
          fit: BoxFit.cover,
          alignment: Alignment.topCenter,
        ),
      ),
    );
  }
}
