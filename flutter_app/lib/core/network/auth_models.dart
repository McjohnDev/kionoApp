class RegisterStartRequest {
  RegisterStartRequest({
    required this.email,
    required this.password,
    required this.deviceName,
  });

  final String email;
  final String password;
  final String deviceName;
}

class RegisterStartResponse {
  RegisterStartResponse({
    required this.challengeId,
    required this.expiresAt,
    required this.resendAvailableAt,
    this.existingUser = false,
  });

  final String challengeId;
  final DateTime expiresAt;
  final DateTime resendAvailableAt;
  final bool existingUser;
}

class SessionUserDto {
  SessionUserDto({
    required this.id,
    required this.email,
    this.avatarUrl,
    this.username,
    this.bio,
    this.phone,
    this.gender,
  });

  final String id;
  final String email;
  final String? avatarUrl;
  final String? username;
  final String? bio;
  final String? phone;
  final String? gender;
}

class AuthSessionResponse {
  AuthSessionResponse({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresInSeconds,
    required this.user,
    this.onboardingCompleted = false,
    this.preferences = const {},
  });

  final String accessToken;
  final String refreshToken;
  final int expiresInSeconds;
  final SessionUserDto user;
  final bool onboardingCompleted;
  final Map<String, dynamic> preferences;
}
