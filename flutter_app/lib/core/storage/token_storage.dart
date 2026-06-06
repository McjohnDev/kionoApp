import "package:riverpod/riverpod.dart";

/// Abstract token storage contract (Sprint 1).
/// Real impl uses flutter_secure_storage (plugin); tests use MockTokenStorage (pure in-memory).
/// This file has no flutter/flutter_secure imports so that pure dart tests (-p vm)
/// can import the provider + mocks without pulling dart:ui.
abstract class TokenStorage {
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });

  Future<String?> getAccessToken();
  Future<String?> getRefreshToken();

  Future<void> clear();

  // Persist onboarding completion flag so we remember across restarts
  Future<void> savePreferencesCompleted(bool completed);
  Future<bool> getPreferencesCompleted();

  /// Cached user profile JSON for offline / fast session restore
  Future<void> saveUserSnapshot(Map<String, dynamic> snapshot);
  Future<Map<String, dynamic>?> getUserSnapshot();
}

/// Unimplemented default so pure tests can import without pulling plugin code.
/// Override with SecureTokenStorage() in app root, or MockTokenStorage in tests.
final secureTokenStorageProvider = Provider<TokenStorage>((ref) {
  throw UnimplementedError(
      'secureTokenStorageProvider must be overridden with SecureTokenStorage (in Flutter context) or MockTokenStorage (in tests)');
});

/// In-memory fake for hermetic pure tests (phone flows, bootstrap, logout, etc).
class MockTokenStorage implements TokenStorage {
  String? _accessToken;
  String? _refreshToken;
  bool _prefsCompleted = false;
  Map<String, dynamic>? _userSnapshot;

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  @override
  Future<String?> getAccessToken() async => _accessToken;

  @override
  Future<String?> getRefreshToken() async => _refreshToken;

  @override
  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _prefsCompleted = false;
    _userSnapshot = null;
  }

  @override
  Future<void> saveUserSnapshot(Map<String, dynamic> snapshot) async {
    _userSnapshot = snapshot;
  }

  @override
  Future<Map<String, dynamic>?> getUserSnapshot() async => _userSnapshot;

  @override
  Future<void> savePreferencesCompleted(bool completed) async {
    _prefsCompleted = completed;
  }

  @override
  Future<bool> getPreferencesCompleted() async => _prefsCompleted;
}
