import "dart:convert";

import "package:flutter_secure_storage/flutter_secure_storage.dart";

import "token_storage.dart";

/// Real implementation backed by flutter_secure_storage plugin.
/// Constructed only in the root ProviderScope overrides (main.dart).
/// Tests use MockTokenStorage from token_storage.dart instead (no plugin dep).
class SecureTokenStorage implements TokenStorage {
  static const _accessTokenKey = "auth_access_token";
  static const _refreshTokenKey = "auth_refresh_token";
  static const _prefsCompletedKey = "preferences_completed";
  static const _userSnapshotKey = "user_snapshot";

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  @override
  Future<String?> getAccessToken() async {
    return _storage.read(key: _accessTokenKey);
  }

  @override
  Future<String?> getRefreshToken() async {
    return _storage.read(key: _refreshTokenKey);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
    await _storage.delete(key: _prefsCompletedKey);
    await _storage.delete(key: _userSnapshotKey);
  }

  @override
  Future<void> saveUserSnapshot(Map<String, dynamic> snapshot) async {
    await _storage.write(key: _userSnapshotKey, value: jsonEncode(snapshot));
  }

  @override
  Future<Map<String, dynamic>?> getUserSnapshot() async {
    final raw = await _storage.read(key: _userSnapshotKey);
    if (raw == null || raw.isEmpty) return null;
    return jsonDecode(raw) as Map<String, dynamic>;
  }

  @override
  Future<void> savePreferencesCompleted(bool completed) async {
    await _storage.write(key: _prefsCompletedKey, value: completed.toString());
  }

  @override
  Future<bool> getPreferencesCompleted() async {
    final value = await _storage.read(key: _prefsCompletedKey);
    return value == "true";
  }
}
