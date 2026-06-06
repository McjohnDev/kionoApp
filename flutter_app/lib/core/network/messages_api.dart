import "package:dio/dio.dart";
import "package:riverpod/riverpod.dart";

import "api_exception.dart";
import "auth_api.dart";

class DirectoryUser {
  DirectoryUser({
    required this.id,
    required this.displayName,
    this.username,
    this.avatarUrl,
    this.gender,
  });

  final String id;
  final String displayName;
  final String? username;
  final String? avatarUrl;
  final String? gender;
}

class ConversationSummary {
  ConversationSummary({
    required this.id,
    required this.type,
    required this.title,
    required this.memberIds,
    this.lastMessage,
    required this.updatedAt,
  });

  final String id;
  final String type;
  final String title;
  final List<String> memberIds;
  final ChatMessage? lastMessage;
  final DateTime updatedAt;
}

class ChatMessage {
  ChatMessage({
    required this.id,
    required this.conversationId,
    required this.senderId,
    required this.senderName,
    required this.content,
    required this.createdAt,
    this.isE2ee = false,
    this.ciphertextB64,
    this.nonceB64,
    this.plaintextPreview,
  });

  final String id;
  final String conversationId;
  final String senderId;
  final String senderName;
  final String content;
  final DateTime createdAt;
  final bool isE2ee;
  final String? ciphertextB64;
  final String? nonceB64;
  final String? plaintextPreview;

  ChatMessage copyWith({String? content, String? plaintextPreview}) {
    return ChatMessage(
      id: id,
      conversationId: conversationId,
      senderId: senderId,
      senderName: senderName,
      content: content ?? this.content,
      createdAt: createdAt,
      isE2ee: isE2ee,
      ciphertextB64: ciphertextB64,
      nonceB64: nonceB64,
      plaintextPreview: plaintextPreview ?? this.plaintextPreview,
    );
  }
}

class MessagesApi {
  MessagesApi(this._dio);

  final Dio _dio;

  static const String _base = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  static const String _conversations = "$_base/api/v1/conversations";
  static const String _users = "$_base/api/v1/users";

  Future<List<DirectoryUser>> listDirectoryUsers() async {
    try {
      final res = await _dio.get("$_users/directory");
      final list = (res.data["users"] as List).cast<Map<String, dynamic>>();
      return list.map((j) {
        final username = j["username"] as String?;
        final phone = j["phone"] as String?;
        return DirectoryUser(
          id: j["id"] as String,
          displayName: username ?? phone ?? "Member",
          username: username,
          avatarUrl: j["avatarUrl"] as String?,
          gender: (j["gender"] ?? j["sex"]) as String?,
        );
      }).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<String> fetchUserPublicKey(String userId) async {
    try {
      final res = await _dio.get("$_users/$userId/e2ee-key");
      return res.data["publicKeyB64"] as String;
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<ConversationSummary>> listConversations() async {
    try {
      final res = await _dio.get(_conversations);
      final list = (res.data["conversations"] as List).cast<Map<String, dynamic>>();
      return list.map(_conversationFromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ConversationSummary> createDirect(String participantUserId) async {
    try {
      final res = await _dio.post(_conversations, data: {"participantUserId": participantUserId});
      return _conversationFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<List<ChatMessage>> listMessages(String conversationId) async {
    try {
      final res = await _dio.get("$_conversations/$conversationId/messages");
      final list = (res.data["messages"] as List).cast<Map<String, dynamic>>();
      return list.map(_messageFromJson).toList();
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ChatMessage> sendMessage(String conversationId, String content) async {
    try {
      final res = await _dio.post(
        "$_conversations/$conversationId/messages",
        data: {"content": content},
      );
      return _messageFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<ChatMessage> sendEncryptedMessage(
    String conversationId, {
    required String ciphertextB64,
    required String nonceB64,
  }) async {
    try {
      final res = await _dio.post(
        "$_conversations/$conversationId/messages",
        data: {
          "isE2ee": true,
          "ciphertextB64": ciphertextB64,
          "nonceB64": nonceB64,
        },
      );
      return _messageFromJson(res.data as Map<String, dynamic>);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  ConversationSummary _conversationFromJson(Map<String, dynamic> j) {
    final last = j["lastMessage"] as Map<String, dynamic>?;
    final members = (j["memberIds"] as List?)?.cast<String>() ?? [];
    return ConversationSummary(
      id: j["id"] as String,
      type: j["type"] as String? ?? "direct",
      title: (j["title"] as String?) ?? "Chat",
      memberIds: members,
      lastMessage: last != null ? _messageFromJson(last) : null,
      updatedAt: DateTime.parse((j["updatedAt"] as String?) ?? DateTime.now().toIso8601String()),
    );
  }

  ChatMessage _messageFromJson(Map<String, dynamic> j) {
    final isE2ee = j["isE2ee"] as bool? ?? false;
    return ChatMessage(
      id: j["id"] as String,
      conversationId: j["conversationId"] as String,
      senderId: j["senderId"] as String,
      senderName: (j["senderName"] as String?) ?? "Member",
      content: (j["content"] as String?) ?? "",
      createdAt: DateTime.parse(j["createdAt"] as String),
      isE2ee: isE2ee,
      ciphertextB64: j["ciphertextB64"] as String?,
      nonceB64: j["nonceB64"] as String?,
      plaintextPreview: isE2ee ? "🔒 Encrypted message" : null,
    );
  }

  Exception _mapError(DioException e) {
    final data = e.response?.data;
    final message = (data is Map ? data["message"] : null) as String? ?? e.message ?? "Messages error";
    final code = (data is Map ? data["error"] : null) as String?;
    return ApiException(message: message, statusCode: e.response?.statusCode, code: code);
  }
}

final messagesApiProvider = Provider<MessagesApi>((ref) {
  return MessagesApi(ref.read(dioProvider));
});
