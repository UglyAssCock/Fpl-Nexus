import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../auth/auth_service.dart';
import '../core/cache/cache_store.dart';
import '../core/network/api_client.dart';
import '../core/storage/secure_store.dart';
import '../core/storage/settings_store.dart';
import 'settings.dart';
import '../data/repositories/fpl_repository.dart';

/// Platform singletons. Overridden in `main()` once storage is opened, and
/// in tests with in-memory implementations.
final keyValueStoreProvider = Provider<KeyValueStore>(
    (ref) => throw UnimplementedError('keyValueStoreProvider not overridden'));

final cacheStoreProvider = Provider<CacheStore>(
    (ref) => throw UnimplementedError('cacheStoreProvider not overridden'));

final secretStoreProvider = Provider<SecretStore>((ref) => SecureSecretStore());

final authServiceProvider = Provider<AuthService>(
    (ref) => AuthService(ref.watch(secretStoreProvider)));

final apiClientProvider = Provider<ApiClient>((ref) {
  final auth = ref.watch(authServiceProvider);
  return ApiClient(tokenProvider: auth.accessToken);
});

final repositoryProvider = Provider<FplRepository>((ref) {
  final saver = ref.watch(settingsProvider.select((s) => s.dataSaver));
  return FplRepository(ref.watch(apiClientProvider), ref.watch(cacheStoreProvider),
      ttlScale: saver ? 3 : 1);
});
