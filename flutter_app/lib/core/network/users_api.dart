import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "../models/post.dart";
import "api_exception.dart";
import "auth_api.dart";
import "feed_api.dart";

class PublicUserProfile {
  const PublicUserProfile({
    required this.id,
    required this.username,
    this.avatarUrl,
    this.bio,
    required this.followerCount,
    required this.followingCount,
    required this.isFollowing,
    required this.isSelf,
    this.gender,
  });

  final String id;
  final String username;
  final String? avatarUrl;
  final String? bio;
  final String? gender;
  final int followerCount;
  final int followingCount;
  final bool isFollowing;
  final bool isSelf;

  String get displayName =>
      username.trim().isNotEmpty ? username.trim() : "Member";

  static PublicUserProfile fromJson(Map<String, dynamic> j) {
    return PublicUserProfile(
      id: j["id"] as String,
      username: (j["username"] as String?) ?? "Member",
      avatarUrl: j["avatarUrl"] as String?,
      bio: j["bio"] as String?,
      followerCount: (j["followerCount"] as num?)?.toInt() ?? 0,
      followingCount: (j["followingCount"] as num?)?.toInt() ?? 0,
      isFollowing: j["isFollowing"] as bool? ?? false,
      isSelf: j["isSelf"] as bool? ?? false,
      gender: (j["gender"] ?? j["sex"]) as String?,
    );
  }
}

class UsernameLookup {
  const UsernameLookup({required this.id, this.username, this.gender});

  final String id;
  final String? username;
  final String? gender;

  static UsernameLookup fromJson(Map<String, dynamic> j) => UsernameLookup(
        id: j["id"] as String,
        username: j["username"] as String?,
        gender: (j["gender"] ?? j["sex"]) as String?,
      );
}

class UsersApi {
  UsersApi(this._dio, this._feedApi);

  final Dio _dio;
  final FeedApi _feedApi;

  static const String _apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  static const String _base = "$_apiBaseUrl/api/v1/users";

  Future<PublicUserProfile> getProfile(String userId) async {
    try {
      final res = await _dio.get("$_base/$userId/profile");
      return PublicUserProfile.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<UsernameLookup?> lookupByUsername(String username) async {
    try {
      final res = await _dio.get("$_base/by-username/${Uri.encodeComponent(username)}");
      return UsernameLookup.fromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw _mapError(e);
    }
  }

  Future<List<Post>> getUserPosts(String userId) async {
    try {
      final res = await _dio.get("$_base/$userId/posts");
      final data = res.data as Map<String, dynamic>;
      final postsJson = (data["posts"] as List).cast<Map<String, dynamic>>();
      return postsJson.map(_feedApi.parsePost).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Exception _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final message =
        (data is Map ? data["message"] : null) as String? ?? e.message ?? "User error";
    final code = (data is Map ? data["error"] : null) as String?;
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final usersApiProvider = Provider<UsersApi>((ref) {
  final dio = ref.read(dioProvider);
  final feedApi = ref.read(feedApiProvider);
  return UsersApi(dio, feedApi);
});
