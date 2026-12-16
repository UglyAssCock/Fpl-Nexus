import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/auth_service.dart';
import '../core/network/api_exception.dart';
import '../core/storage/settings_store.dart';
import '../core/utils/json.dart';
import '../data/models/entry.dart';
import 'core_providers.dart';

/// How the active account is connected.
///
/// * [SessionMode.none]   — browsing public data only.
/// * [SessionMode.manager] — linked to a public Manager ID (read-only).
/// * [SessionMode.signedIn] — signed in with the official Premier League
///   account; can view the upcoming squad and submit changes.
enum SessionMode { none, manager, signedIn }

/// Maximum number of FPL teams that can be saved for quick switching.
const kMaxAccounts = 30;

/// An FPL team saved on this device. Only public, non-secret details are
/// kept here; sign-in tokens live in encrypted storage, per account.
@immutable
class SavedAccount {
  const SavedAccount({
    required this.managerId,
    this.teamName = '',
    this.managerName = '',
    this.signedIn = false,
  });

  final int managerId;
  final String teamName;
  final String managerName;

  /// Whether this account has a stored Premier League sign-in.
  final bool signedIn;

  String get title => teamName.isEmpty ? 'Manager $managerId' : teamName;

  SavedAccount copyWith({String? teamName, String? managerName, bool? signedIn}) => SavedAccount(
        managerId: managerId,
        teamName: teamName ?? this.teamName,
        managerName: managerName ?? this.managerName,
        signedIn: signedIn ?? this.signedIn,
      );

  Json toJson() => {'id': managerId, 'team': teamName, 'manager': managerName};

  static SavedAccount fromJson(Json j) => SavedAccount(
        managerId: asInt(j['id']),
        teamName: asString(j['team']),
        managerName: asString(j['manager']),
      );
}

@immutable
class SessionState {
  const SessionState({
    this.managerId,
    this.signedIn = false,
    this.ready = false,
    this.accounts = const [],
  });

  /// The active account's Manager ID.
  final int? managerId;

  /// Whether the active account is signed in.
  final bool signedIn;
  final bool ready;

  /// Every saved account, in the order they were added.
  final List<SavedAccount> accounts;

  SessionMode get mode => signedIn
      ? SessionMode.signedIn
      : managerId != null
          ? SessionMode.manager
          : SessionMode.none;

  bool get hasManager => managerId != null;

  SavedAccount? get active =>
      accounts.where((a) => a.managerId == managerId).firstOrNull;

  bool get canAddAccount => accounts.length < kMaxAccounts;

  SessionState copyWith({
    int? Function()? managerId,
    bool? signedIn,
    bool? ready,
    List<SavedAccount>? accounts,
  }) =>
      SessionState(
        managerId: managerId == null ? this.managerId : managerId(),
        signedIn: signedIn ?? this.signedIn,
        ready: ready ?? this.ready,
        accounts: accounts ?? this.accounts,
      );
}

class SessionNotifier extends Notifier<SessionState> {
  static const _kManager = 'manager_id';
  static const _kAccounts = 'accounts_v1';

  KeyValueStore get _kv => ref.read(keyValueStoreProvider);
  AuthService get _auth => ref.read(authServiceProvider);

  @override
  SessionState build() {
    final id = _kv.get<int>(_kManager);
    var accounts = _readAccounts();
    if (id != null && !accounts.any((a) => a.managerId == id)) {
      accounts = [...accounts, SavedAccount(managerId: id)];
    }
    _auth.onSessionExpired = _onExpired;
    Future.microtask(_restore);
    return SessionState(managerId: id, accounts: accounts);
  }

  List<SavedAccount> _readAccounts() {
    final raw = _kv.get<String>(_kAccounts);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return asMapList(jsonDecode(raw))
          .map(SavedAccount.fromJson)
          .where((a) => a.managerId > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> _persist() async {
    await _kv.set(_kAccounts, jsonEncode([for (final a in state.accounts) a.toJson()]));
    await _kv.set(_kManager, state.managerId);
  }

  Future<void> _restore() async {
    var accounts = [...state.accounts];
    var active = state.managerId;

    // One-time move of a single-account sign-in to per-account storage.
    final legacy = await _auth.migrateLegacy();
    if (legacy != null) {
      if (!accounts.any((a) => a.managerId == legacy)) {
        accounts.add(SavedAccount(managerId: legacy));
      }
      active ??= legacy;
    }

    accounts = [
      for (final a in accounts) a.copyWith(signedIn: await _auth.hasTokensFor(a.managerId)),
    ];
    final tokens = await _auth.useAccount(active);
    state = SessionState(
      managerId: active,
      signedIn: tokens != null,
      ready: true,
      accounts: accounts,
    );
    await _persist();
  }

  void _onExpired() {
    final id = state.managerId;
    state = state.copyWith(
      signedIn: false,
      ready: true,
      accounts: [
        for (final a in state.accounts) a.managerId == id ? a.copyWith(signedIn: false) : a,
      ],
    );
  }

  List<SavedAccount> _upsert(SavedAccount acc) {
    final i = state.accounts.indexWhere((a) => a.managerId == acc.managerId);
    if (i < 0) return [...state.accounts, acc];
    return [...state.accounts]..[i] = acc;
  }

  void _checkRoom(int id) {
    if (!state.accounts.any((a) => a.managerId == id) && !state.canAddAccount) {
      throw const ApiException(ApiErrorKind.rejected,
          'You can save up to $kMaxAccounts teams. Remove one in Accounts first.');
    }
  }

  /// Validates a public Manager ID, saves it (or refreshes its details) and
  /// makes it the active account.
  Future<Entry> linkManager(int id) async {
    if (id <= 0 || id > 999999999) {
      throw const ApiException(ApiErrorKind.rejected, 'Enter a valid Manager ID.');
    }
    _checkRoom(id);
    final entry = (await ref.read(repositoryProvider).entry(id, force: true)).data;
    final signedIn = await _auth.hasTokensFor(id);
    final existing = state.accounts.where((a) => a.managerId == id).firstOrNull;
    final acc = (existing ?? SavedAccount(managerId: id))
        .copyWith(teamName: entry.teamName, managerName: entry.managerName, signedIn: signedIn);
    await _auth.useAccount(id);
    state = SessionState(
      managerId: id,
      signedIn: signedIn,
      ready: true,
      accounts: _upsert(acc),
    );
    await _persist();
    return entry;
  }

  /// Completes sign-in with tokens captured from the official login page.
  /// The tokens are saved under the team they belong to, which becomes the
  /// active account. On any failure the previous account stays active.
  Future<int> completeSignIn(AuthTokens tokens) async {
    final previous = state.managerId;
    _auth.usePending(tokens);
    try {
      final me = await ref.read(repositoryProvider).me();
      final id = me.entry;
      if (id == null) {
        throw const ApiException(ApiErrorKind.notFound,
            'This account has no Fantasy team yet. Create one on the official site first.');
      }
      _checkRoom(id);
      await _auth.commitPending(id);

      var acc = state.accounts.where((a) => a.managerId == id).firstOrNull ??
          SavedAccount(managerId: id);
      try {
        final e = (await ref.read(repositoryProvider).entry(id, force: true)).data;
        acc = acc.copyWith(teamName: e.teamName, managerName: e.managerName);
      } catch (_) {
        // Names are cosmetic; keep the sign-in even if this request fails.
      }
      state = SessionState(
        managerId: id,
        signedIn: true,
        ready: true,
        accounts: _upsert(acc.copyWith(signedIn: true)),
      );
      await _persist();
      return id;
    } catch (e) {
      _auth.discardPending();
      await _auth.useAccount(previous);
      rethrow;
    }
  }

  /// Makes a saved account the active one.
  Future<void> switchTo(int id) async {
    if (!state.accounts.any((a) => a.managerId == id)) return;
    final tokens = await _auth.useAccount(id);
    state = state.copyWith(managerId: () => id, signedIn: tokens != null, ready: true);
    await _persist();
  }

  /// Signs the active account out of its Premier League session. With
  /// [forgetManager] the account is also removed from this device.
  Future<void> signOut({bool forgetManager = false}) async {
    final id = state.managerId;
    if (id == null) {
      await _auth.clear();
      return;
    }
    if (forgetManager) return removeAccount(id);
    await _auth.clear();
    await ref.read(repositoryProvider).clearAuthCache(id);
    state = state.copyWith(
      signedIn: false,
      ready: true,
      accounts: [
        for (final a in state.accounts) a.managerId == id ? a.copyWith(signedIn: false) : a,
      ],
    );
    await _persist();
  }

  /// Removes a saved account and deletes its sign-in. If it was active, the
  /// first remaining account (if any) becomes active.
  Future<void> removeAccount(int id) async {
    await _auth.clearFor(id);
    await ref.read(repositoryProvider).clearAuthCache(id);
    final rest = state.accounts.where((a) => a.managerId != id).toList();
    var active = state.managerId;
    var signedIn = state.signedIn;
    if (active == id) {
      active = rest.firstOrNull?.managerId;
      signedIn = (await _auth.useAccount(active)) != null;
    }
    state = SessionState(managerId: active, signedIn: signedIn, ready: true, accounts: rest);
    await _persist();
  }

  /// Moves an account in the list (for drag-to-reorder).
  Future<void> reorder(int oldIndex, int newIndex) async {
    final list = [...state.accounts];
    if (oldIndex < 0 || oldIndex >= list.length) return;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex.clamp(0, list.length), item);
    state = state.copyWith(accounts: list);
    await _persist();
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
