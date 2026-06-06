import 'package:riverpod/riverpod.dart';

import 'api_exception.dart';
import 'auth_models.dart';
import 'profile_api.dart';

/// Phase 1 phone-only auth API (GAP-06).
abstract class AuthApi {
  Future<RegisterStartResponse> phoneStart(
    String phone, {
    bool ageAttested = false,
    bool guidelinesAccepted = false,
  });
  Future<AuthSessionResponse> phoneVerify({
    required String challengeId,
    required String otpCode,
    required String deviceName,
    bool ageAttested = false,
    bool guidelinesAccepted = false,
    String? totpCode,
  });
  Future<void> resendOtp(String challengeId);
  Future<void> cancelChallenge(String challengeId);

  Future<AuthSessionResponse> refresh({
    required String refreshToken,
    required String deviceName,
  });
  Future<void> logout({required String refreshToken, required String deviceName});
  Future<void> logoutAll({required String deviceName});
}

class MockAuthApi implements AuthApi {
  final Map<String, String> _otpByChallenge = {};

  @override
  Future<RegisterStartResponse> phoneStart(
    String phone, {
    bool ageAttested = false,
    bool guidelinesAccepted = false,
  }) async {
    final challengeId = _randomId();
    _otpByChallenge[challengeId] = "123456";
    return RegisterStartResponse(
      challengeId: challengeId,
      expiresAt: DateTime.now().add(const Duration(minutes: 10)),
      resendAvailableAt: DateTime.now().add(const Duration(seconds: 60)),
    );
  }

  @override
  Future<AuthSessionResponse> phoneVerify({
    required String challengeId,
    required String otpCode,
    required String deviceName,
    bool ageAttested = false,
    bool guidelinesAccepted = false,
    String? totpCode,
  }) async {
    final expected = _otpByChallenge[challengeId];
    if (expected == null || otpCode != expected) {
      throw const ApiException(message: "Invalid OTP", code: "otp_invalid");
    }
    return AuthSessionResponse(
      accessToken: "mock_access_token",
      refreshToken: "mock_refresh_token",
      expiresInSeconds: 900,
      user: SessionUserDto(id: _randomId(), email: "", username: "mockuser", avatarUrl: null),
    );
  }

  @override
  Future<void> resendOtp(String challengeId) async {
    if (!_otpByChallenge.containsKey(challengeId)) {
      throw const ApiException(message: "Challenge not found");
    }
    _otpByChallenge[challengeId] = "123456";
  }

  @override
  Future<void> cancelChallenge(String challengeId) async {}

  @override
  Future<AuthSessionResponse> refresh({
    required String refreshToken,
    required String deviceName,
  }) async {
    return AuthSessionResponse(
      accessToken: "mock_refreshed_access",
      refreshToken: "mock_new_refresh",
      expiresInSeconds: 900,
      user: SessionUserDto(id: _randomId(), email: "", username: "mockuser", avatarUrl: null),
    );
  }

  @override
  Future<void> logout({
    required String refreshToken,
    required String deviceName,
  }) async {}

  @override
  Future<void> logoutAll({required String deviceName}) async {}

  String _randomId() => List.generate(
    16,
    (_) => DateTime.now().microsecondsSinceEpoch.toRadixString(16),
  ).join();
}

class MockProfileApi implements ProfileApi {
  @override
  Future<void> updatePreferences(
    PreferencesPayload payload, {
    String? avatarUrl,
    String? username,
    String? bio,
    String? gender,
  }) async {
    if (payload.language.isEmpty || payload.denomination.isEmpty) {
      throw const ApiException(message: "Invalid preferences");
    }
  }

  @override
  Future<MeResponse> getMe() async {
    return MeResponse(
      id: "mock-user",
      email: "",
      phone: "+1234567890",
      avatarUrl: null,
      username: "mockuser",
      bio: "Living by grace and sharing the light.",
      preferences: {"language": "en", "denomination": "non_denom", "interests": []},
    );
  }

  @override
  Future<NotificationPreferences> getNotificationPreferences() async {
    return const NotificationPreferences(
      pushEnabled: true,
      pushComments: true,
      pushReactions: true,
      pushSocial: true,
      pushGroups: true,
      pushPosts: true,
    );
  }

  @override
  Future<NotificationPreferences> updateNotificationPreferences({
    required bool pushEnabled,
    required bool pushComments,
    required bool pushReactions,
    required bool pushSocial,
    required bool pushGroups,
    required bool pushPosts,
  }) async {
    return NotificationPreferences(
      pushEnabled: pushEnabled,
      pushComments: pushComments,
      pushReactions: pushReactions,
      pushSocial: pushSocial,
      pushGroups: pushGroups,
      pushPosts: pushPosts,
    );
  }
}

final authApiProvider = Provider<AuthApi>((ref) {
  throw UnimplementedError(
      'authApiProvider must be overridden with RealAuthApi (in Flutter context) or MockAuthApi (in tests)');
});

final profileApiProvider = Provider<ProfileApi>((ref) {
  throw UnimplementedError(
      'profileApiProvider must be overridden with RealProfileApi (in Flutter context) or MockProfileApi (in tests)');
});
