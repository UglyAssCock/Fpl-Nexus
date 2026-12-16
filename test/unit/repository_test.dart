import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:nexus_xi/core/cache/cache_store.dart';
import 'package:nexus_xi/core/network/api_client.dart';
import 'package:nexus_xi/core/network/api_exception.dart';
import 'package:nexus_xi/data/repositories/fpl_repository.dart';

import '../helpers/fake_http.dart';
import '../helpers/fixtures.dart';

void main() {
  late FakeAdapter http;
  late MemoryCacheStore cache;
  late FplRepository repo;
  late ApiClient api;

  setUp(() {
    http = FakeAdapter((o) {
      if (o.path.endsWith('/bootstrap-static/')) return FakeResponse(200, fixtureText('bootstrap.json'));
      if (o.path.endsWith('/fixtures/')) return FakeResponse(200, fixtureText('fixtures.json'));
      if (o.path.contains('/entry/404/')) return FakeResponse(404, '"Not found."');
      if (o.path.contains('/entry/')) return FakeResponse(200, fixtureText('entry.json'));
      return FakeResponse(404, '');
    });
    cache = MemoryCacheStore();
    api = ApiClient(dio: fakeDio(http), maxRetries: 0);
    repo = FplRepository(api, cache);
  });

  test('fetches and caches bootstrap; second read served from cache', () async {
    final first = await repo.bootstrap();
    expect(first.offline, isFalse);
    expect(first.data.currentGw, 15);
    expect(http.requests, hasLength(1));

    final second = await repo.bootstrap();
    expect(second.data.teams, hasLength(20));
    expect(http.requests, hasLength(1), reason: 'fresh cache must not hit network');
  });

  test('force refresh bypasses cache', () async {
    await repo.bootstrap();
    await repo.bootstrap(force: true);
    expect(http.requests, hasLength(2));
  });

  test('offline: stale cache is served and flagged offline', () async {
    await repo.fixtures();
    http.offline = true;
    final r = await repo.fixtures(force: true);
    expect(r.offline, isTrue);
    expect(r.data, isNotEmpty);
  });

  test('offline with no cache surfaces an offline error', () async {
    http.offline = true;
    await expectLater(
      repo.bootstrap(),
      throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.offline)),
    );
  });

  test('404 is not masked by cached data', () async {
    await expectLater(
      repo.entry(404),
      throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.notFound)),
    );
  });

  test('HTML maintenance page is rejected, not cached', () async {
    http.handler = (o) => FakeResponse(200, '<html><body>The game is being updated.</body></html>');
    await expectLater(repo.bootstrap(), throwsA(isA<ApiException>()));
    expect(await cache.read('/bootstrap-static/'), isNull);
  });

  test('rate limiting is retried, honouring Retry-After', () async {
    var calls = 0;
    http.handler = (o) {
      calls++;
      return calls == 1
          ? FakeResponse(429, '', headers: {'retry-after': ['1']})
          : FakeResponse(200, fixtureText('entry.json'));
    };
    final retrying = FplRepository(ApiClient(dio: fakeDio(http), maxRetries: 2), cache);
    final r = await retrying.entry(1234567);
    expect(r.data.id, 1234567);
    expect(calls, 2);
  });

  group('authenticated requests', () {
    test('without a session, auth endpoints fail with unauthorized and never hit the network', () async {
      await expectLater(
        repo.myTeam(1),
        throwsA(isA<ApiException>().having((e) => e.kind, 'kind', ApiErrorKind.unauthorized)),
      );
      expect(http.requests, isEmpty);
    });

    test('token goes in X-Api-Authorization; a 401 triggers exactly one refresh', () async {
      final seen = <String?>[];
      http.handler = (o) {
        seen.add(o.headers['X-Api-Authorization'] as String?);
        return seen.length == 1 ? FakeResponse(401, '{"detail":"expired"}') : FakeResponse(200, '{"player":null}');
      };
      final forced = <bool>[];
      api.tokenProvider = ({bool forceRefresh = false}) async {
        forced.add(forceRefresh);
        return forceRefresh ? 'fresh' : 'stale';
      };
      await repo.me();
      expect(seen, ['Bearer stale', 'Bearer fresh']);
      expect(forced, [false, true]);
    });

    test('POST transfers is never retried and FPL errors are surfaced', () async {
      http.handler = (o) => FakeResponse(400, jsonEncode({
            'non_field_errors': ['You can only have 3 players from one team.']
          }));
      api.tokenProvider = ({bool forceRefresh = false}) async => 'token';
      final retrying = FplRepository(ApiClient(dio: fakeDio(http), maxRetries: 3)..tokenProvider = api.tokenProvider, cache);
      await expectLater(
        retrying.submitTransfers(entryId: 1, event: 16, transfers: [
          (inId: 1, outId: 2, purchasePrice: 50, sellingPrice: 50),
        ]),
        throwsA(isA<ApiException>()
            .having((e) => e.kind, 'kind', ApiErrorKind.rejected)
            .having((e) => e.details, 'details', contains('3 players'))),
      );
      expect(http.requests, hasLength(1));
      final body = jsonDecode(http.requests.single.data as String) as Map;
      expect(body['confirmed'], isTrue);
      expect((body['transfers'] as List).single['element_in'], 1);
    });
  });

  test('data saver keeps cached data longer', () async {
    await repo.bootstrap();
    // Age the cache entry past the normal TTL but within 3x.
    final entry = (await cache.read('/bootstrap-static/'))!;
    await cache.write('/bootstrap-static/', entry.body,
        at: DateTime.now().subtract(CachePolicy.bootstrap * 2));
    final saver = FplRepository(api, cache, ttlScale: 3);
    await saver.bootstrap();
    expect(http.requests, hasLength(1), reason: 'data saver served the aged cache');
    await repo.bootstrap();
    expect(http.requests, hasLength(2), reason: 'normal mode refetches stale data');
  });

  test('clearCache empties the store', () async {
    await repo.bootstrap();
    expect(await cache.sizeBytes(), greaterThan(0));
    await repo.clearCache();
    expect(await cache.sizeBytes(), 0);
  });
}
