import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/theme/app_theme.dart';
import 'ad_providers.dart';

/// Explains a rewarded unlock *before* any ad is shown, then grants the
/// reward only if the SDK confirms it was earned.
Future<bool> offerReward(BuildContext context, WidgetRef ref, RewardFeature f) async {
  final manager = ref.read(adManagerProvider);
  manager.prepareRewarded();
  final accepted = await showModalBottomSheet<bool>(
    context: context, useRootNavigator: true,
    builder: (ctx) => _RewardSheet(feature: f),
  );
  if (accepted != true || !context.mounted) return false;
  final earned = await manager.showRewarded();
  if (!context.mounted) return earned;
  if (earned) {
    await ref.read(rewardProvider.notifier).grant(f);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${f.title} unlocked for 24 hours.')));
    }
  } else {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('No reward — the ad was not completed or is not available right now.')));
  }
  return earned;
}

class _RewardSheet extends ConsumerWidget {
  const _RewardSheet({required this.feature});
  final RewardFeature feature;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final manager = ref.watch(adManagerProvider);
    final t = Theme.of(context).textTheme;
    final c = AppColors.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.xl),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.workspace_premium_rounded, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: Gap.s),
            Expanded(child: Text(feature.title, style: t.titleLarge)),
          ]),
          const SizedBox(height: Gap.m),
          Text(feature.description, style: t.bodyMedium),
          const SizedBox(height: Gap.m),
          Text(
            'Watch one short optional video ad to unlock this for 24 hours. '
            'The reward is only granted if the ad is watched to the end. '
            'Your FPL team, transfers and league results are never affected.',
            style: t.bodySmall?.copyWith(color: c.muted),
          ),
          const SizedBox(height: Gap.xl),
          ValueListenableBuilder<bool>(
            valueListenable: manager.rewardedReady,
            builder: (context, ready, _) => SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: ready ? () => Navigator.pop(context, true) : null,
                icon: const Icon(Icons.play_circle_fill_rounded),
                label: Text(ready
                    ? 'Watch ad to unlock'
                    : manager.enabled
                        ? 'Loading ad…'
                        : 'Ads unavailable right now'),
              ),
            ),
          ),
          const SizedBox(height: Gap.s),
          SizedBox(
            width: double.infinity,
            child: TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Not now')),
          ),
        ]),
      ),
    );
  }
}
