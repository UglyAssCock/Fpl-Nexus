import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../state/data_providers.dart';
import '../state/settings.dart';
import 'notification_service.dart';

/// Keeps scheduled reminders in sync with settings and the latest official
/// deadlines / kickoff times. Re-runs whenever any input changes.
final reminderSyncProvider = FutureProvider<int>((ref) async {
  final s = ref.watch(settingsProvider);
  final prefs = ReminderPrefs(
    deadline: s.notifyDeadline,
    deadlineLeadMinutes: s.deadlineLeadMinutes,
    kickoff: s.notifyKickoff,
    favouriteOnly: s.notifyFavouriteOnly,
    wrapUp: s.notifyResults,
    favouriteTeamId: ref.watch(myEntryProvider).value?.data.favouriteTeam,
  );
  if (!prefs.any) {
    await NotificationService.instance.cancelAll();
    return 0;
  }
  try {
    final b = await ref.watch(bootstrapProvider.future);
    final f = await ref.watch(fixturesProvider.future);
    return await NotificationService.instance
        .reschedule(bootstrap: b.data, fixtures: f.data, prefs: prefs);
  } catch (_) {
    return 0;
  }
});
