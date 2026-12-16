import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../core/network/api_exception.dart';
import '../data/models/entry.dart';
import 'core_providers.dart';

/// How the user is connected.
///
/// * [SessionMode.none]   — browsing public data only.
/// * [SessionMode.manager] — linked to a public Manager ID (read-only).
/// * [SessionMode.signedIn] — signed in with the official Premier League
///   account; can view the upcoming squad and submit changes.
enum SessionMode { none, manager, signedIn }

@immutable
class SessionState {
  const SessionState({this.managerId, this.signedIn = false, this.ready = false});
  final int? managerId;
  final bool signedIn;
  final bool ready;

  SessionMode get mode => signedIn
      ? SessionMode.signedIn
      : managerId != null
          ? SessionMode.manager
          : SessionMode.none;

  bool get hasManager => managerId != null;
}

class SessionNotifier extends Notifier<SessionState> {
  static const _kManager = 'manager_id';

  @override
  SessionState build() {
    final id = ref.read(keyValueStoreProvider).get<int>(_kManager);
    final auth = ref.read(authServiceProvider);
    auth.onSessionExpired = _onExpired;
    // Restore secure session asynchronously.
    Future.microtask(_restore);
    return SessionState(managerId: id);
  }

  Future<void> _restore() async {
    final auth = ref.read(authServiceProvider);
    final tokens = await auth.load();
    final entry = await auth.storedEntryId();
    state = SessionState(
      managerId: entry ?? state.managerId,
      signedIn: tokens != null,
      ready: true,
    );
  }

  void _onExpired() {
    state = SessionState(managerId: state.managerId, signedIn: false, ready: true);
  }

  /// Validates and links a public Manager ID.
  Future<Entry> linkManager(int id) async {
    if (id <= 0 || id > 999999999) {
      throw const ApiException(ApiErrorKind.rejected, 'Enter a valid Manager ID.');
    }
    final entry = await ref.read(repositoryProvider).entry(id, force: true);
    await ref.read(keyValueStoreProvider).set(_kManager, id);
    state = SessionState(managerId: id, signedIn: state.signedIn, ready: true);
    return entry.data;
  }

  /// Completes sign-in with tokens captured from the official login page.
  Future<int> completeSignIn(AuthTokens tokens) async {
    final auth = ref.read(authServiceProvider);
    await auth.save(tokens);
    try {
      final me = await ref.read(repositoryProvider).me();
      final entry = me.entry;
      if (entry == null) {
        await auth.clear();
        throw const ApiException(ApiErrorKind.notFound,
            'This account has no Fantasy team yet. Create one on the official site first.');
      }
      await auth.saveEntryId(entry);
      await ref.read(keyValueStoreProvider).set(_kManager, entry);
      state = SessionState(managerId: entry, signedIn: true, ready: true);
      return entry;
    } catch (e) {
      await auth.clear();
      rethrow;
    }
  }

  /// Signs out of the Premier League account (keeps nothing secret).
  Future<void> signOut({bool forgetManager = false}) async {
    final auth = ref.read(authServiceProvider);
    final id = state.managerId;
    await auth.clear();
    if (id != null) await ref.read(repositoryProvider).clearAuthCache(id);
    if (forgetManager) {
      await ref.read(keyValueStoreProvider).remove(_kManager);
    }
    state = SessionState(
        managerId: forgetManager ? null : id, signedIn: false, ready: true);
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
