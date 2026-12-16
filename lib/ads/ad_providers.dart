import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config/ad_config.dart';
import '../state/core_providers.dart';
import 'ad_manager.dart';

final adManagerProvider = Provider<AdManager>((ref) {
  final m = AdManager();
  ref.onDispose(m.dispose);
  return m;
});

/// Optional rewarded unlocks. Purely cosmetic/analytical extras — nothing
/// that affects FPL gameplay or league results, and nothing essential.
enum RewardFeature {
  extraCompareSlots('Extra comparison slots',
      'Compare up to 5 players side by side instead of 3.'),
  extraLeagueCompare('Compare more league rivals',
      'Compare up to 6 managers from a league at once instead of 2.'),
  advancedInsights('Advanced insights report',
      'Unlock the expected-stats deep dive: xGI per 90, over/under-performance and value efficiency tables.');

  const RewardFeature(this.title, this.description);
  final String title;
  final String description;

  String get storageKey => 'reward_until_$name';
}

@immutable
class RewardState {
  const RewardState(this.until);
  final Map<RewardFeature, DateTime> until;

  bool isUnlocked(RewardFeature f) {
    final t = until[f];
    return t != null && t.isAfter(DateTime.now());
  }

  Duration remaining(RewardFeature f) {
    final t = until[f];
    if (t == null) return Duration.zero;
    final d = t.difference(DateTime.now());
    return d.isNegative ? Duration.zero : d;
  }
}

class RewardNotifier extends Notifier<RewardState> {
  @override
  RewardState build() {
    final kv = ref.read(keyValueStoreProvider);
    return RewardState({
      for (final f in RewardFeature.values)
        if (kv.get<int>(f.storageKey) != null)
          f: DateTime.fromMillisecondsSinceEpoch(kv.get<int>(f.storageKey)!),
    });
  }

  /// Only called after the SDK confirmed `onUserEarnedReward`.
  Future<void> grant(RewardFeature f) async {
    final until = DateTime.now().add(AdConfig.rewardDuration);
    await ref.read(keyValueStoreProvider).set(f.storageKey, until.millisecondsSinceEpoch);
    state = RewardState({...state.until, f: until});
  }
}

final rewardProvider = NotifierProvider<RewardNotifier, RewardState>(RewardNotifier.new);
