import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../storage/app_storage.dart';

/// Encrypted storage backed by the Android Keystore or the iOS Keychain. On the
/// web the key sits in the browser, so the protection there is limited.
class SecureStore implements KeyValueStore {
  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> remove(String key) => _storage.delete(key: key);
}
