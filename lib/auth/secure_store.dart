import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api_client.dart';

/// Android Keystore and iOS Keychain.
class SecureTokenStore implements TokenStore {
  const SecureTokenStore();
  static const _storage = FlutterSecureStorage();

  @override
  Future<String?> read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      // A restored or reset keystore cannot decrypt old values; start signed out.
      await _storage.deleteAll();
      return null;
    }
  }

  @override
  Future<void> write(String key, String? value) => _storage.write(key: key, value: value);
}
