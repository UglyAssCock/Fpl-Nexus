import 'package:hive_ce/hive.dart';

class CacheEntry {
  const CacheEntry(this.body, this.fetchedAt);
  final String body;
  final DateTime fetchedAt;

  Duration get age => DateTime.now().difference(fetchedAt);
}

/// Key/value store for raw API responses with a fetch timestamp.
abstract class CacheStore {
  Future<CacheEntry?> read(String key);
  Future<void> write(String key, String body, {DateTime? at});
  Future<void> remove(String key);
  Future<void> clear();
  Future<int> sizeBytes();
}

class HiveCacheStore implements CacheStore {
  HiveCacheStore(this._box);
  final Box<dynamic> _box;

  static const boxName = 'api_cache_v1';

  static Future<HiveCacheStore> open() async =>
      HiveCacheStore(await Hive.openBox<dynamic>(boxName));

  @override
  Future<CacheEntry?> read(String key) async {
    final v = _box.get(key);
    if (v is Map && v['b'] is String && v['t'] is int) {
      return CacheEntry(
          v['b'] as String, DateTime.fromMillisecondsSinceEpoch(v['t'] as int));
    }
    return null;
  }

  @override
  Future<void> write(String key, String body, {DateTime? at}) => _box.put(key, {
        'b': body,
        't': (at ?? DateTime.now()).millisecondsSinceEpoch,
      });

  @override
  Future<void> remove(String key) => _box.delete(key);

  @override
  Future<void> clear() async {
    await _box.clear();
    await _box.compact();
  }

  @override
  Future<int> sizeBytes() async {
    var total = 0;
    for (final v in _box.values) {
      if (v is Map && v['b'] is String) total += (v['b'] as String).length;
    }
    return total;
  }
}

/// In-memory implementation, used in tests.
class MemoryCacheStore implements CacheStore {
  final Map<String, CacheEntry> _map = {};

  @override
  Future<CacheEntry?> read(String key) async => _map[key];

  @override
  Future<void> write(String key, String body, {DateTime? at}) async =>
      _map[key] = CacheEntry(body, at ?? DateTime.now());

  @override
  Future<void> remove(String key) async => _map.remove(key);

  @override
  Future<void> clear() async => _map.clear();

  @override
  Future<int> sizeBytes() async =>
      _map.values.fold<int>(0, (a, e) => a + e.body.length);
}
