import "package:dio/dio.dart";

import "api_exception.dart";

class PreferencesPayload {
  PreferencesPayload({
    required this.language,
    required this.denomination,
    required this.interests,
  });

  final String language;
  final String denomination;
  final List<String> interests;
}

class MeResponse {
  MeResponse({
    required this.id,
    required this.email,
    required this.preferences,
    this.phone,
    this.avatarUrl,
    this.username,
    this.bio,
    this.gender,
    this.onboardingCompleted = false,
    this.notificationPreferences,
  });

  final String id;
  final String email;
  final Map<String, dynamic> preferences;
  final String? phone;
  final String? avatarUrl;
  final String? username;
  final String? bio;
  final String? gender;
  final bool onboardingCompleted;
  final NotificationPreferences? notificationPreferences;
}

class NotificationPreferences {
  const NotificationPreferences({
    required this.pushEnabled,
    required this.pushComments,
    required this.pushReactions,
    required this.pushSocial,
    required this.pushGroups,
    required this.pushPosts,
  });

  final bool pushEnabled;
  final bool pushComments;
  final bool pushReactions;
  final bool pushSocial;
  final bool pushGroups;
  final bool pushPosts;

  static NotificationPreferences fromJson(Map<String, dynamic> j) => NotificationPreferences(
        pushEnabled: j["pushEnabled"] as bool? ?? true,
        pushComments: j["pushComments"] as bool? ?? true,
        pushReactions: j["pushReactions"] as bool? ?? true,
        pushSocial: j["pushSocial"] as bool? ?? true,
        pushGroups: j["pushGroups"] as bool? ?? true,
        pushPosts: j["pushPosts"] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        "pushEnabled": pushEnabled,
        "pushComments": pushComments,
        "pushReactions": pushReactions,
        "pushSocial": pushSocial,
        "pushGroups": pushGroups,
        "pushPosts": pushPosts,
      };
}

abstract class ProfileApi {
  Future<void> updatePreferences(
    PreferencesPayload payload, {
    String? avatarUrl,
    String? username,
    String? bio,
    String? gender,
  });
  Future<MeResponse> getMe();
  Future<NotificationPreferences> getNotificationPreferences();
  Future<NotificationPreferences> updateNotificationPreferences({
    required bool pushEnabled,
    required bool pushComments,
    required bool pushReactions,
    required bool pushSocial,
    required bool pushGroups,
    required bool pushPosts,
  });
}

const String _apiBaseUrl = String.fromEnvironment(
  "API_BASE_URL",
  defaultValue: "http://localhost:4000",
);

class RealProfileApi implements ProfileApi {
  RealProfileApi(this._dio);

  final Dio _dio;

  @override
  Future<void> updatePreferences(
    PreferencesPayload payload, {
    String? avatarUrl,
    String? username,
    String? bio,
    String? gender,
  }) async {
    try {
      final data = {
        "language": payload.language,
        "denomination": payload.denomination,
        "interests": payload.interests,
      };
      if (avatarUrl != null) data["avatarUrl"] = avatarUrl;
      if (username != null) data["username"] = username;
      if (bio != null) data["bio"] = bio;
      if (gender != null) data["gender"] = gender;
      await _dio.patch(
        "$_apiBaseUrl/profile/preferences",
        data: data,
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Failed to save preferences";
      throw ApiException(message: message, statusCode: status);
    }
  }

  @override
  Future<MeResponse> getMe() async {
    try {
      final res = await _dio.get("$_apiBaseUrl/me");

      final data = res.data as Map<String, dynamic>;
      return MeResponse(
        id: data["id"] as String,
        email: (data["email"] as String?) ?? "",
        phone: data["phone"] as String?,
        avatarUrl: data["avatarUrl"] as String?,
        username: data["username"] as String?,
        bio: data["bio"] as String?,
        gender: (data["gender"] ?? data["sex"]) as String?,
        onboardingCompleted: data["onboardingCompleted"] as bool? ?? false,
        preferences: (data["preferences"] as Map?)?.cast<String, dynamic>() ?? {},
        notificationPreferences: data["notificationPreferences"] != null
            ? NotificationPreferences.fromJson(
                (data["notificationPreferences"] as Map).cast<String, dynamic>(),
              )
            : null,
      );
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Failed to load profile";
      throw ApiException(message: message, statusCode: status);
    }
  }

  @override
  Future<NotificationPreferences> getNotificationPreferences() async {
    try {
      final res = await _dio.get("$_apiBaseUrl/profile/notification-preferences");
      return NotificationPreferences.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Failed to load notification preferences";
      throw ApiException(message: message, statusCode: status);
    }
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
    try {
      final res = await _dio.patch(
        "$_apiBaseUrl/profile/notification-preferences",
        data: {
          "pushEnabled": pushEnabled,
          "pushComments": pushComments,
          "pushReactions": pushReactions,
          "pushSocial": pushSocial,
          "pushGroups": pushGroups,
          "pushPosts": pushPosts,
        },
      );
      return NotificationPreferences.fromJson((res.data as Map).cast<String, dynamic>());
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      final data = e.response?.data;
      final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Failed to save notification preferences";
      throw ApiException(message: message, statusCode: status);
    }
  }
}
