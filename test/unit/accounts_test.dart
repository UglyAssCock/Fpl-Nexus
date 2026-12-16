import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/auth/auth_service.dart';
import 'package:nexus_xi/core/cache/cache_store.dart';
import 'package:nexus_xi/core/network/api_client.dart';
import 'package:nexus_xi/core/network/api_exception.dart';
import 'package:nexus_xi/core/storage/secure_store.dart';
import 'package:nexus_xi/core/storage/settings_store.dart';
import 'package:nexus_xi/state/core_providers.dart';
import 'package:nexus_xi/state/session.dart';

import '../helpers/fake_http.dart';
import '../helpers/fixtures.dart';

/// Entry JSON for any Manager ID, with a team name derived from the ID.
String entryFor(int id) {
  final j = fixtureJson('entry.json')! as Map<String, dynamic>;
  return jsonEncode({...j, 'id': id, 'name': 'Team $id', 'player_first_name': 'Boss', 'player_last_name': '$id'});
}

class Harness {
  Harness({Map<String, Object> kv = const {}, Map<String, String> secrets = const {}}) {
    kv.forEach(store.set);
    secrets.forEach(this.secrets.write);
    http = FakeAdapter((o) {
      final auth = o.headers['X-Api-Authorization']?.toString();
      if (o.path.endsWith('/me/')) {
        final entry = switch (auth) {
          'Bearer token-B' => 222,
          'Bearer token-C' => 333,
          'Bearer no-team' => null,
          _ => -1,
        };
        if (entry == -1) return FakeResponse(401, '{"detail":"no"}');
        return FakeResponse(200, jsonEncode({'player': {'entry': entry, 'first_name': 'x', 'last_name': 'y'}}));
      }
      final m = RegExp(r'/entry/(\d+)/$').firstMatch(o.path);
      if (m != null) {
        final id = int.parse(m.group(1)!);
        if (id == 404) return FakeResponse(404, '"Not found."');
        return FakeResponse(200, entryFor(id));
      }
      return FakeResponse(404, '"Not found."');
    });
    container = ProviderContainer(overrides: [
      keyValueStoreProvider.overrideWithValue(store),
      cacheStoreProvider.overrideWithValue(MemoryCacheStore()),
      secretStoreProvider.overrideWithValue(this.secrets),
      apiClientProvider.overrideWith((ref) => ApiClient(
            dio: fakeDio(http),
            maxRetries: 0,
            tokenProvider: ref.watch(authServiceProvider).accessToken,
          )),
    ]);
  }

  final store = MemoryKeyValueStore();
  final secrets = MemorySecretStore();
  late final FakeAdapter http;
  late final ProviderContainer container;

  SessionNotifier get n => container.read(sessionProvider.notifier);
  SessionState get s => container.read(sessionProvider);
  AuthService get auth => container.read(authServiceProvider);

  Future<void> ready() async {
    container.read(sessionProvider);
    for (var i = 0; i < 20 && !s.ready; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(s.ready, isTrue);
  }
}

AuthTokens tok(String access) =>
    AuthTokens(accessToken: access, refreshToken: 'r-$access', expiresAt: DateTime.now().add(const Duration(hours: 1)));

void main() {
  test('linking several Manager IDs saves each and makes the last active', () async {
    final h = Harness();
    await h.ready();
    await h.n.linkManager(111);
    await h.n.linkManager(222);
    expect(h.s.accounts.map((a) => a.managerId), [111, 222]);
    expect(h.s.managerId, 222);
    expect(h.s.active!.teamName, 'Team 222');
    expect(h.s.signedIn, isFalse);

    // Re-linking an existing team does not duplicate it.
    await h.n.linkManager(111);
    expect(h.s.accounts, hasLength(2));
    expect(h.s.managerId, 111);

    // Persisted and restored on the next launch.
    final again = Harness(kv: Map.of(h.store.values.cast<String, Object>()));
    await again.ready();
    expect(again.s.accounts.map((a) => a.title), ['Team 111', 'Team 222']);
    expect(again.s.managerId, 111);
  });

  test('switching changes the active team; unknown IDs are ignored', () async {
    final h = Harness();
    await h.ready();
    await h.n.linkManager(111);
    await h.n.linkManager(222);
    await h.n.switchTo(111);
    expect(h.s.managerId, 111);
    await h.n.switchTo(999);
    expect(h.s.managerId, 111);
  });

  test('at most 30 teams; an existing team can still be re-linked', () async {
    final thirty = jsonEncode([for (var i = 1; i <= kMaxAccounts; i++) {'id': i, 'team': 'T$i', 'manager': ''}]);
    final h = Harness(kv: {'accounts_v1': thirty, 'manager_id': 1});
    await h.ready();
    expect(h.s.accounts, hasLength(30));
    expect(h.s.canAddAccount, isFalse);
    await expectLater(
      h.n.linkManager(31),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('30'))),
    );
    expect(h.s.accounts, hasLength(30));
    await h.n.linkManager(7);
    expect(h.s.managerId, 7);
  });

  test('each signed-in team keeps its own tokens', () async {
    final h = Harness();
    await h.ready();
    await h.n.completeSignIn(tok('token-B'));
    expect(h.s.managerId, 222);
    expect(h.s.signedIn, isTrue);

    await h.n.completeSignIn(tok('token-C'));
    expect(h.s.managerId, 333);
    expect(h.s.accounts.map((a) => (a.managerId, a.signedIn)), [(222, true), (333, true)]);

    await h.n.switchTo(222);
    expect(await h.auth.accessToken(), 'token-B');
    await h.n.switchTo(333);
    expect(await h.auth.accessToken(), 'token-C');

    // Signing out one team leaves the other signed in.
    await h.n.signOut();
    expect(h.s.signedIn, isFalse);
    expect(await h.auth.hasTokensFor(333), isFalse);
    expect(await h.auth.hasTokensFor(222), isTrue);
    expect(h.s.accounts.firstWhere((a) => a.managerId == 333).signedIn, isFalse);
  });

  test('a failed sign-in keeps the previous team and its session', () async {
    final h = Harness();
    await h.ready();
    await h.n.completeSignIn(tok('token-B'));
    await expectLater(h.n.completeSignIn(tok('no-team')), throwsA(isA<ApiException>()));
    expect(h.s.managerId, 222);
    expect(h.s.signedIn, isTrue);
    expect(await h.auth.accessToken(), 'token-B');
    expect(h.s.accounts, hasLength(1));
  });

  test('removing the active team deletes its sign-in and activates the next', () async {
    final h = Harness();
    await h.ready();
    await h.n.linkManager(111);
    await h.n.completeSignIn(tok('token-B'));
    await h.n.removeAccount(222);
    expect(await h.auth.hasTokensFor(222), isFalse);
    expect(h.s.accounts.map((a) => a.managerId), [111]);
    expect(h.s.managerId, 111);
    expect(h.s.signedIn, isFalse);

    await h.n.removeAccount(111);
    expect(h.s.accounts, isEmpty);
    expect(h.s.managerId, isNull);
  });

  test('a single-account sign-in from an older version is migrated', () async {
    final exp = '${DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch}';
    final h = Harness(kv: {'manager_id': 222}, secrets: {
      'pl_access_token': 'token-B',
      'pl_refresh_token': 'r',
      'pl_expires_at': exp,
      'pl_entry_id': '222',
    });
    await h.ready();
    expect(h.s.managerId, 222);
    expect(h.s.signedIn, isTrue);
    expect(h.s.accounts.single.signedIn, isTrue);
    expect(await h.secrets.read('pl_access_token'), isNull, reason: 'legacy keys removed');
    expect(await h.auth.accessToken(), 'token-B');
  });

  test('reorder moves an account', () async {
    final h = Harness();
    await h.ready();
    for (final id in [1, 2, 3]) {
      await h.n.linkManager(id);
    }
    await h.n.reorder(2, 0);
    expect(h.s.accounts.map((a) => a.managerId), [3, 1, 2]);
  });
}
