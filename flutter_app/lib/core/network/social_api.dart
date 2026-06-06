import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "api_exception.dart";
import "auth_api.dart";

class SocialUserSummary {
  SocialUserSummary({
    required this.id,
    this.username,
    this.phone,
    this.avatarUrl,
  });

  final String id;
  final String? username;
  final String? phone;
  final String? avatarUrl;

  String get displayName {
    if (username != null && username!.trim().isNotEmpty) return username!.trim();
    if (phone != null && phone!.isNotEmpty) return phone!;
    return "Member";
  }

  static SocialUserSummary fromJson(Map<String, dynamic> j) => SocialUserSummary(
        id: j["id"] as String,
        username: j["username"] as String?,
        phone: j["phone"] as String?,
        avatarUrl: j["avatarUrl"] as String?,
      );
}

class AppNotification {
  AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.actorId,
    this.actorName,
    this.targetId,
    this.body,
    this.readAt,
  });

  final String id;
  final String type;
  final String? actorId;
  final String? actorName;
  final String? targetId;
  final String? body;
  final String? readAt;
  final DateTime createdAt;

  bool get isUnread => readAt == null;

  static AppNotification fromJson(Map<String, dynamic> j) {
    return AppNotification(
      id: j['id'] as String,
      type: j['type'] as String,
      actorId: j['actorId'] as String?,
      actorName: j['actorName'] as String?,
      targetId: j['targetId'] as String?,
      body: j['body'] as String?,
      readAt: j['readAt'] as String?,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );
  }
}

class FriendRequest {
  FriendRequest({
    required this.id,
    required this.fromUserId,
    required this.toUserId,
    required this.status,
    required this.createdAt,
    this.fromName,
  });

  final String id;
  final String fromUserId;
  final String toUserId;
  final String status;
  final String? fromName;
  final DateTime createdAt;

  static FriendRequest fromJson(Map<String, dynamic> j) {
    return FriendRequest(
      id: j['id'] as String,
      fromUserId: j['fromUserId'] as String,
      toUserId: j['toUserId'] as String,
      status: j['status'] as String,
      fromName: j['fromName'] as String?,
      createdAt: DateTime.parse(j['createdAt'] as String),
    );
  }
}

class SocialApi {
  SocialApi(this._dio);

  final Dio _dio;

  static const String _apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  static const String _base = "$_apiBaseUrl/api/v1/social";

  Future<({List<AppNotification> notifications, int unreadCount})> listNotifications({
    DateTime? since,
  }) async {
    try {
      final params = since != null ? {"since": since.toUtc().toIso8601String()} : null;
      final res = await _dio.get("$_base/notifications", queryParameters: params);
      final data = res.data as Map<String, dynamic>;
      final list = (data['notifications'] as List).cast<Map<String, dynamic>>();
      return (
        notifications: list.map(AppNotification.fromJson).toList(),
        unreadCount: (data['unreadCount'] as num?)?.toInt() ?? 0,
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> markRead(String notificationId) async {
    try {
      await _dio.post("$_base/notifications/$notificationId/read");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> markAllRead() async {
    try {
      await _dio.post("$_base/notifications/read-all");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<FriendRequest> sendFriendRequest(String toUserId) async {
    try {
      final res = await _dio.post("$_base/friend-requests", data: {"toUserId": toUserId});
      return FriendRequest.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<FriendRequest>> listIncomingFriendRequests() async {
    try {
      final res = await _dio.get("$_base/friend-requests");
      final data = res.data as Map<String, dynamic>;
      final list = (data['requests'] as List).cast<Map<String, dynamic>>();
      return list.map(FriendRequest.fromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> acceptFriendRequest(String requestId) async {
    try {
      await _dio.post("$_base/friend-requests/$requestId/accept");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> declineFriendRequest(String requestId) async {
    try {
      await _dio.post("$_base/friend-requests/$requestId/decline");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> followUser(String userId) async {
    try {
      await _dio.post("$_base/follow/$userId");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> unfollowUser(String userId) async {
    try {
      await _dio.delete("$_base/follow/$userId");
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<bool> isFollowing(String userId) async {
    try {
      final res = await _dio.get("$_base/follow/$userId/status");
      final data = res.data as Map<String, dynamic>;
      return data['following'] as bool? ?? false;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<String>> listFollowingIds() async {
    try {
      final res = await _dio.get("$_base/following");
      final data = res.data as Map<String, dynamic>;
      final users = (data['users'] as List).cast<Map<String, dynamic>>();
      return users.map((u) => u['id'] as String).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<SocialUserSummary>> listFollowing(String userId) async {
    try {
      final res = await _dio.get("$_apiBaseUrl/api/v1/users/$userId/following");
      final data = res.data as Map<String, dynamic>;
      final users = (data['users'] as List).cast<Map<String, dynamic>>();
      return users.map(SocialUserSummary.fromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<SocialUserSummary>> listFollowers(String userId) async {
    try {
      final res = await _dio.get("$_apiBaseUrl/api/v1/users/$userId/followers");
      final data = res.data as Map<String, dynamic>;
      final users = (data['users'] as List).cast<Map<String, dynamic>>();
      return users.map(SocialUserSummary.fromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Exception _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Social error";
    final code = (data is Map ? data["error"] : null) as String?;
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final socialApiProvider = Provider<SocialApi>((ref) {
  return SocialApi(ref.read(dioProvider));
});
