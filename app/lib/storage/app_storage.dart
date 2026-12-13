import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Minimal string store, so tests and a future backend can replace it.
abstract class KeyValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> remove(String key);
}

class PreferencesStore implements KeyValueStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  @override
  Future<String?> read(String key) => _preferences.getString(key);

  @override
  Future<void> write(String key, String value) =>
      _preferences.setString(key, value);

  @override
  Future<void> remove(String key) => _preferences.remove(key);
}

class MemoryStore implements KeyValueStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> remove(String key) async {
    values.remove(key);
  }
}

/// JSON storage with ordered writes. Failures are logged, never thrown: the app
/// keeps monitoring even if the phone cannot save.
class AppStorage {
  AppStorage(this._store);

  static const settingsKey = 'vitasense.settings';
  static const connectionKey = 'vitasense.connection';
  static const historyKey = 'vitasense.history';
  static const eventsKey = 'vitasense.events';

  // Keys written by the earlier prototype.
  static const legacyAppearanceKey = 'vitasense.demo.appearance';
  static const legacyNotificationsKey = 'vitasense.demo.notifications';

  final KeyValueStore _store;
  Future<void> _queue = Future<void>.value();

  Future<Object?> readJson(String key) async {
    try {
      final raw = await _store.read(key);
      return raw == null ? null : jsonDecode(raw);
    } catch (error) {
      debugPrint('Storage read failed for $key: $error');
      return null;
    }
  }

  Future<void> writeJson(String key, Object value) {
    final snapshot = jsonEncode(value);
    return _enqueue(key, () => _store.write(key, snapshot));
  }

  Future<void> remove(String key) => _enqueue(key, () => _store.remove(key));

  Future<void> _enqueue(String key, Future<void> Function() action) {
    return _queue = _queue.then((_) async {
      try {
        await action();
      } catch (error) {
        debugPrint('Storage write failed for $key: $error');
      }
    });
  }
}
