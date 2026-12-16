import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/auth/auth_service.dart';
import 'package:nexus_xi/core/storage/secure_store.dart';

import '../helpers/fake_http.dart';

void main() {
  AuthTokens tokens({Duration expiresIn = const Duration(hours: 1), String? refresh = 'r1'}) =>
      AuthTokens(accessToken: 'a1', refreshToken: refresh, expiresAt: DateTime.now().add(expiresIn));

  test('parses the oidc-client-ts user object', () {
    final t = AuthTokens.fromOidcUser({
      'access_token': 'abc',
      'refresh_token': 'def',
      'expires_at': 2000000000,
      'profile': {'email': 'ignored@example.com'},
    })!;
    expect(t.accessToken, 'abc');
    expect(t.refreshToken, 'def');
    expect(t.expiresAt.millisecondsSinceEpoch, 2000000000 * 1000);
    expect(AuthTokens.fromOidcUser({'id_token': 'x'}), isNull);
  });

  test('tokens are persisted only in the secret store and restored', () async {
    final store = MemorySecretStore();
    final auth = AuthService(store, dio: fakeDio(FakeAdapter((_) => FakeResponse(500, ''))));
    await auth.save(tokens());
    await auth.saveEntryId(42);

    final restored = AuthService(store, dio: fakeDio(FakeAdapter((_) => FakeResponse(500, ''))));
    expect((await restored.load())!.accessToken, 'a1');
    expect(await restored.storedEntryId(), 42);
    expect(await restored.accessToken(), 'a1');
  });

  test('refreshes when expiring, rotating the refresh token, single-flight', () async {
    final store = MemorySecretStore();
    final http = FakeAdapter((o) => FakeResponse(200,
        '{"access_token":"a2","refresh_token":"r2","expires_in":3600,"token_type":"Bearer"}'));
    final auth = AuthService(store, dio: fakeDio(http, baseUrl: ''));
    await auth.save(tokens(expiresIn: const Duration(seconds: 10)));

    final results = await Future.wait([auth.accessToken(), auth.accessToken()]);
    expect(results, ['a2', 'a2']);
    expect(http.requests, hasLength(1), reason: 'concurrent callers share one refresh');
    final req = http.requests.single;
    expect(req.uri.toString(), contains('account.premierleague.com/as/token'));
    expect(req.data.toString(), contains('grant_type'));
    expect((await auth.load())!.refreshToken, 'r2');
  });

  test('rejected refresh clears the session and notifies', () async {
    final store = MemorySecretStore();
    final auth = AuthService(store,
        dio: fakeDio(FakeAdapter((o) => FakeResponse(400, '{"error":"invalid_grant"}')), baseUrl: '')
          ..options.validateStatus = (s) => s != null && s < 500);
    var expired = false;
    auth.onSessionExpired = () => expired = true;
    await auth.save(tokens(expiresIn: Duration.zero));
    expect(await auth.accessToken(), isNull);
    expect(expired, isTrue);
    expect(await auth.load(), isNull);
  });

  test('clear removes every stored secret', () async {
    final store = MemorySecretStore();
    final auth = AuthService(store);
    await auth.save(tokens());
    await auth.saveEntryId(1);
    await auth.clear();
    expect(await auth.load(), isNull);
    expect(await auth.storedEntryId(), isNull);
  });
}
