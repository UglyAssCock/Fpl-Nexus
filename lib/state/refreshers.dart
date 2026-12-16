import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core_providers.dart';
import 'data_providers.dart';
import 'session.dart';

/// Pull-to-refresh helpers: re-fetch from the network (bypassing the cache
/// TTL), then invalidate the providers so the UI rebuilds. Errors are
/// swallowed here because the providers themselves surface them (and fall
/// back to cached data).
class Refresh {
  Refresh._();

  static Future<void> _safe(Future<void> Function() f) async {
    try {
      await f();
    } catch (_) {}
  }

  static Future<void> core(WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    await Future.wait([
      _safe(() => repo.bootstrap(force: true)),
      _safe(() => repo.fixtures(force: true)),
    ]);
    ref.invalidate(bootstrapProvider);
    ref.invalidate(fixturesProvider);
  }

  static Future<void> home(WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final s = ref.read(sessionProvider);
    final id = s.managerId;
    await Future.wait([
      _safe(() => repo.bootstrap(force: true)),
      if (id != null) _safe(() => repo.entry(id, force: true)),
      if (id != null) _safe(() => repo.history(id, force: true)),
      if (id != null && s.signedIn) _safe(() => repo.myTeam(id, force: true)),
    ]);
    ref.invalidate(bootstrapProvider);
    ref.invalidate(myEntryProvider);
    ref.invalidate(myHistoryProvider);
    ref.invalidate(myTeamProvider);
    ref.invalidate(mySquadProvider);
  }

  static Future<void> squad(WidgetRef ref) async {
    final repo = ref.read(repositoryProvider);
    final s = ref.read(sessionProvider);
    final id = s.managerId;
    if (id == null) return;
    final b = ref.read(bootstrapProvider).value?.data;
    await Future.wait([
      if (s.signedIn) _safe(() => repo.myTeam(id, force: true)),
      if (b?.currentGw != null)
        _safe(() => repo.picks(id, b!.currentGw!, force: true)),
    ]);
    ref.invalidate(myTeamProvider);
    ref.invalidate(picksProvider);
    ref.invalidate(mySquadProvider);
  }

  static Future<void> live(WidgetRef ref, int gw) async {
    final repo = ref.read(repositoryProvider);
    final id = ref.read(sessionProvider).managerId;
    await Future.wait([
      _safe(() => repo.live(gw, force: true)),
      _safe(() => repo.fixtures(force: true)),
      if (id != null) _safe(() => repo.picks(id, gw, force: true)),
    ]);
    ref.invalidate(liveProvider(gw));
    ref.invalidate(fixturesProvider);
    ref.invalidate(picksProvider);
  }
}
