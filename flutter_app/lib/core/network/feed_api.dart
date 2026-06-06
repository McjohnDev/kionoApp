import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "../models/post.dart";
import "../models/feed_comment.dart";
import "api_exception.dart";
import "auth_api.dart"; // for dioProvider

class FeedApi {
  FeedApi(this._dio);

  final Dio _dio;

  static const String _apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  static const String _postsBase = "$_apiBaseUrl/api/v1/posts";

  Future<List<Post>> listPosts({
    int limit = 50,
    String? type,
    String? search,
    int offset = 0,
    String? feed,
    String? groupId,
    String? mode,
  }) async {
    try {
      final params = <String, dynamic>{"limit": limit, "offset": offset};
      if (type != null) params["type"] = type;
      if (search != null && search.isNotEmpty) params["search"] = search;
      if (feed != null && feed.isNotEmpty) params["feed"] = feed;
      if (groupId != null && groupId.isNotEmpty) params["groupId"] = groupId;
      if (mode != null && mode.isNotEmpty) params["mode"] = mode;
      final res = await _dio.get("$_postsBase/feed", queryParameters: params);
      final data = res.data as Map<String, dynamic>;
      final postsJson = (data["posts"] as List).cast<Map<String, dynamic>>();
      return postsJson.map((j) => _postFromJson(j)).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Post> createPost(String content, {String postType = 'text', String? imageUrl, String visibility = 'public', String? scriptureRef, String? groupId}) async {
    try {
      final data = <String, dynamic>{"content": content, "postType": postType, "visibility": visibility};
      if (imageUrl != null) data["imageUrl"] = imageUrl;
      if (scriptureRef != null) data["scriptureRef"] = scriptureRef;
      if (groupId != null) data["groupId"] = groupId;
      final res = await _dio.post(_postsBase, data: data);
      return _postFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Post> reactPost(String postId, {String reactionType = 'amen'}) async {
    try {
      final res = await _dio.post("$_postsBase/$postId/react", data: {"reactionType": reactionType});
      return _postFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Post> likePost(String postId) async {
    try {
      final res = await _dio.post("$_postsBase/$postId/like");
      return _postFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Post> joinPrayer(String postId) async {
    try {
      final res = await _dio.post("$_postsBase/$postId/join-prayer");
      return _postFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<Post>> getMyPosts() async {
    try {
      final res = await _dio.get("$_postsBase/me/posts");
      final data = res.data as Map<String, dynamic>;
      final postsJson = (data["posts"] as List).cast<Map<String, dynamic>>();
      return postsJson.map((j) => _postFromJson(j)).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Post> getPost(String postId) async {
    try {
      final res = await _dio.get("$_postsBase/$postId");
      final data = res.data as Map<String, dynamic>;
      return _postFromJson(data["post"] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<CommentPage> listComments(
    String postId, {
    int offset = 0,
    int limit = 20,
  }) async {
    try {
      final res = await _dio.get(
        "$_postsBase/$postId/comments",
        queryParameters: {"offset": offset, "limit": limit},
      );
      final data = res.data as Map<String, dynamic>;
      final commentsJson = (data["comments"] as List).cast<Map<String, dynamic>>();
      return CommentPage(
        comments: commentsJson.map((j) => _commentFromJson(j)).toList(),
        hasMore: data["hasMore"] as bool? ?? false,
        total: (data["total"] as num?)?.toInt() ?? commentsJson.length,
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<CommentLikeResult> likeComment(String commentId) async {
    try {
      final res = await _dio.post("$_postsBase/comments/$commentId/like");
      final data = res.data as Map<String, dynamic>;
      return CommentLikeResult(
        likeCount: (data["likeCount"] as num).toInt(),
        likedByMe: data["likedByMe"] as bool? ?? false,
      );
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Comment> addComment(String postId, String content, {String? parentId}) async {
    try {
      final data = <String, dynamic>{"content": content};
      if (parentId != null) data["parentId"] = parentId;
      final res = await _dio.post("$_postsBase/$postId/comments", data: data);
      return _commentFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> reportPost(String postId, {String reason = 'other'}) async {
    try {
      final res = await _dio.post("$_postsBase/$postId/report", data: {"reason": reason});
      return (res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  /// Real media upload (photo or video). Returns server path e.g. "/uploads/123-abc.jpg"
  Future<String> uploadMedia(String localFilePath) async {
    try {
      final fileName = localFilePath.split(RegExp(r'[/\\]')).last;
      final formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          localFilePath,
          filename: fileName,
        ),
      });
      final res = await _dio.post("$_apiBaseUrl/upload", data: formData);
      final data = res.data as Map<String, dynamic>;
      final url = data['url'] as String?;
      if (url == null || url.isEmpty) {
        throw const ApiException(message: "Upload did not return a url");
      }
      final base = _apiBaseUrl.endsWith('/') ? _apiBaseUrl.substring(0, _apiBaseUrl.length - 1) : _apiBaseUrl;
      return url.startsWith('http') ? url : '$base$url';
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Post parsePost(Map<String, dynamic> j) => _postFromJson(j);

  Post _postFromJson(Map<String, dynamic> j) {
    final countsRaw = j["reactionCounts"] as Map<String, dynamic>?;
    Map<String, int>? reactionCounts;
    if (countsRaw != null) {
      reactionCounts = countsRaw.map((k, v) => MapEntry(k, (v as num).toInt()));
    }
    final myReaction = j["myReaction"] as String?;
    final likeCount = (j["likeCount"] as num?)?.toInt() ?? 0;
    final isLiked = myReaction == 'amen' || myReaction == 'like' || (j["isLikedByMe"] as bool?) == true;

    final postType = (j["postType"] as String?) ?? 'text';
    return Post(
      id: j["id"] as String,
      authorId: j["authorId"] as String,
      authorName: j["authorName"] as String,
      content: j["content"] as String,
      createdAt: DateTime.parse(j["createdAt"] as String),
      likeCount: likeCount,
      isLikedByMe: isLiked,
      myReaction: myReaction,
      reactionCounts: reactionCounts,
      postType: postType,
      prayerCount: (j["prayerCount"] as num?)?.toInt() ?? 0,
      imageUrl: j["imageUrl"] as String?,
      visibility: (j["visibility"] as String?) ?? 'public',
      authorAvatarUrl: j["authorAvatarUrl"] as String?,
      scriptureRef: j["scriptureRef"] as String?,
      prayingCount: reactionCounts?['praying'],
      isPrayerWall: postType == 'prayer_request',
      joinedPrayerByMe: j["joinedPrayerByMe"] as bool? ?? false,
      groupId: j["groupId"] as String?,
      groupName: j["groupName"] as String?,
      commentCount: (j["commentCount"] as num?)?.toInt() ?? 0,
      authorGender: (j["authorGender"] ?? j["authorSex"]) as String?,
    );
  }

  Comment _commentFromJson(Map<String, dynamic> j) {
    return Comment(
      id: j["id"] as String,
      postId: j["postId"] as String,
      authorId: j["authorId"] as String,
      authorName: j["authorName"] as String,
      content: j["content"] as String,
      createdAt: DateTime.parse(j["createdAt"] as String),
      parentId: j["parentId"] as String?,
      likeCount: (j["likeCount"] as num?)?.toInt() ?? 0,
      likedByMe: j["likedByMe"] as bool? ?? false,
    );
  }

  Exception _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Feed error";
    final code = (data is Map ? data["error"] : null) as String?;
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final feedApiProvider = Provider<FeedApi>((ref) {
  final dio = ref.read(dioProvider);
  return FeedApi(dio);
});

class Comment {
  Comment({
    required this.id,
    required this.postId,
    required this.authorId,
    required this.authorName,
    required this.content,
    required this.createdAt,
    this.parentId,
    this.likeCount = 0,
    this.likedByMe = false,
  });

  final String id;
  final String postId;
  final String authorId;
  final String authorName;
  final String content;
  final DateTime createdAt;
  final String? parentId;
  final int likeCount;
  final bool likedByMe;

  FeedComment toFeedComment() => FeedComment(
        id: id,
        postId: postId,
        authorId: authorId,
        authorName: authorName,
        content: content,
        createdAt: createdAt,
        parentId: parentId,
        amens: likeCount,
        likedByMe: likedByMe,
      );
}

class CommentPage {
  const CommentPage({
    required this.comments,
    required this.hasMore,
    required this.total,
  });

  final List<Comment> comments;
  final bool hasMore;
  final int total;
}

class CommentLikeResult {
  const CommentLikeResult({required this.likeCount, required this.likedByMe});

  final int likeCount;
  final bool likedByMe;
}
