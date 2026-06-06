import 'package:dio/dio.dart';
import 'package:riverpod/riverpod.dart';

import 'api_exception.dart';
import 'auth_api.dart';

class StoryItem {
  StoryItem({
    required this.id,
    required this.authorId,
    required this.authorName,
    required this.mediaUrl,
    required this.mediaType,
    required this.createdAt,
    required this.expiresAt,
    this.authorAvatarUrl,
  });

  final String id;
  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final String mediaUrl;
  final String mediaType;
  final DateTime createdAt;
  final DateTime expiresAt;

  bool get isVideo => mediaType == 'video';
}

class StoryAuthorRing {
  StoryAuthorRing({
    required this.authorId,
    required this.authorName,
    required this.hasUnseen,
    required this.stories,
    this.authorAvatarUrl,
  });

  final String authorId;
  final String authorName;
  final String? authorAvatarUrl;
  final bool hasUnseen;
  final List<StoryItem> stories;

  String get previewUrl => stories.isNotEmpty ? stories.last.mediaUrl : '';
}

class StoriesApi {
  StoriesApi(this._dio);

  final Dio _dio;

  static const String _base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:4000',
  );

  static const String _storiesBase = '$_base/api/v1/stories';

  Future<List<StoryAuthorRing>> listStories() async {
    try {
      final res = await _dio.get(_storiesBase);
      final data = res.data as Map<String, dynamic>;
      final authors = (data['authors'] as List).cast<Map<String, dynamic>>();
      return authors.map(_ringFromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<StoryItem> createStory({required String mediaUrl, required String mediaType}) async {
    try {
      final res = await _dio.post(_storiesBase, data: {
        'mediaUrl': mediaUrl,
        'mediaType': mediaType,
      });
      return _storyFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<void> markViewed(String storyId) async {
    try {
      await _dio.post('$_storiesBase/$storyId/view');
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  StoryAuthorRing _ringFromJson(Map<String, dynamic> j) {
    final storiesJson = (j['stories'] as List).cast<Map<String, dynamic>>();
    return StoryAuthorRing(
      authorId: j['authorId'] as String,
      authorName: j['authorName'] as String,
      authorAvatarUrl: j['authorAvatarUrl'] as String?,
      hasUnseen: j['hasUnseen'] as bool? ?? false,
      stories: storiesJson.map(_storyFromJson).toList(),
    );
  }

  StoryItem _storyFromJson(Map<String, dynamic> j) {
    return StoryItem(
      id: j['id'] as String,
      authorId: j['authorId'] as String,
      authorName: j['authorName'] as String,
      authorAvatarUrl: j['authorAvatarUrl'] as String?,
      mediaUrl: j['mediaUrl'] as String,
      mediaType: (j['mediaType'] as String?) ?? 'image',
      createdAt: DateTime.parse(j['createdAt'] as String),
      expiresAt: DateTime.parse(j['expiresAt'] as String),
    );
  }

  Exception _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    final message = (data is Map ? data['message'] : null) as String? ?? e.message ?? 'Stories error';
    final code = (data is Map ? data['error'] : null) as String?;
    return ApiException(message: message, statusCode: status, code: code);
  }
}

final storiesApiProvider = Provider<StoriesApi>((ref) {
  return StoriesApi(ref.read(dioProvider));
});
