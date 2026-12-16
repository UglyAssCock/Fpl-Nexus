import 'package:hive_ce/hive.dart';

/// Key/value persistence for non-sensitive preferences.
abstract class KeyValueStore {
  T? get<T>(String key);
  Future<void> set(String key, Object? value);
  Future<void> remove(String key);
}

class HiveKeyValueStore implements KeyValueStore {
  HiveKeyValueStore(this._box);
  final Box<dynamic> _box;
  static const boxName = 'settings_v1';

  static Future<HiveKeyValueStore> open() async =>
      HiveKeyValueStore(await Hive.openBox<dynamic>(boxName));

  @override
  T? get<T>(String key) {
    final v = _box.get(key);
    return v is T ? v : null;
  }

  @override
  Future<void> set(String key, Object? value) =>
      value == null ? _box.delete(key) : _box.put(key, value);

  @override
  Future<void> remove(String key) => _box.delete(key);
}

class MemoryKeyValueStore implements KeyValueStore {
  final Map<String, Object?> values = {};
  @override
  T? get<T>(String key) {
    final v = values[key];
    return v is T ? v : null;
  }

  @override
  Future<void> set(String key, Object? value) async =>
      value == null ? values.remove(key) : values[key] = value;

  @override
  Future<void> remove(String key) async => values.remove(key);
}
