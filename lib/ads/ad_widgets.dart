import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/ad_config.dart';
import 'ad_providers.dart';

/// Anchored adaptive banner. Reserves no space until an ad has loaded, so a
/// failed request never leaves an empty gap, and never overlaps navigation
/// (it is placed in the page layout, not floated over content).
class AdaptiveBanner extends ConsumerStatefulWidget {
  const AdaptiveBanner({super.key});

  @override
  ConsumerState<AdaptiveBanner> createState() => _AdaptiveBannerState();
}

class _AdaptiveBannerState extends ConsumerState<AdaptiveBanner> {
  BannerAd? _ad;
  bool _loaded = false;
  int? _width;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width = MediaQuery.sizeOf(context).width.truncate();
    if (width != _width) {
      _width = width;
      _load(width);
    }
  }

  Future<void> _load(int width) async {
    final manager = ref.read(adManagerProvider);
    if (!manager.enabled) return;
    final size = await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || size == null) return;
    await _ad?.dispose();
    _loaded = false;
    final ad = BannerAd(
      adUnitId: AdConfig.bannerId,
      size: size,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (ad) {
          if (!mounted) {
            ad.dispose();
            return;
          }
          setState(() => _loaded = true);
        },
        onAdFailedToLoad: (ad, err) {
          ad.dispose();
          if (mounted) setState(() => _ad = null);
        },
      ),
    );
    setState(() => _ad = ad);
    await ad.load();
  }

  @override
  void dispose() {
    _ad?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ad = _ad;
    if (ad == null || !_loaded) return const SizedBox.shrink();
    return SafeArea(
      top: false,
      child: Container(
        color: Theme.of(context).colorScheme.surface,
        alignment: Alignment.center,
        width: double.infinity,
        height: ad.size.height.toDouble(),
        child: SizedBox(
          width: ad.size.width.toDouble(),
          height: ad.size.height.toDouble(),
          child: AdWidget(ad: ad),
        ),
      ),
    );
  }
}

/// Marks the subtree as a protected flow (no full-screen ads) while mounted.
class ProtectedFlow extends ConsumerStatefulWidget {
  const ProtectedFlow({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<ProtectedFlow> createState() => _ProtectedFlowState();
}

class _ProtectedFlowState extends ConsumerState<ProtectedFlow> {
  late final manager = ref.read(adManagerProvider);

  @override
  void initState() {
    super.initState();
    manager.enterProtectedFlow();
  }

  @override
  void dispose() {
    manager.exitProtectedFlow();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
