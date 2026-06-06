import "dart:async";

import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:socket_io_client/socket_io_client.dart" as io;

import "../storage/token_storage.dart";
import "messages_api.dart";

typedef MessageHandler = void Function(ChatMessage message);
typedef TypingHandler = void Function(String conversationId, String userId, bool isTyping);

class ChatSocketService {
  ChatSocketService(this._tokenStorage);

  final TokenStorage _tokenStorage;
  io.Socket? _socket;
  final _messageHandlers = <MessageHandler>[];
  final _typingHandlers = <TypingHandler>[];

  static const String _apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: "http://localhost:4000",
  );

  bool get isConnected => _socket?.connected == true;

  Future<void> connect() async {
    if (_socket?.connected == true) return;
    final token = await _tokenStorage.getAccessToken();
    if (token == null || token.isEmpty) return;

    _socket?.dispose();
    _socket = io.io(
      _apiBaseUrl,
      io.OptionBuilder()
          .setTransports(["websocket"])
          .setAuth({"token": token})
          .enableAutoConnect()
          .build(),
    );

    _socket!
      ..onConnect((_) {})
      ..on("message:new", (data) {
        if (data is! Map) return;
        final raw = data["message"];
        if (raw is! Map) return;
        final msg = _parseMessage(Map<String, dynamic>.from(raw as Map));
        for (final h in List<MessageHandler>.from(_messageHandlers)) {
          h(msg);
        }
      })
      ..on("typing", (data) {
        if (data is! Map) return;
        final convId = data["conversationId"] as String?;
        final userId = data["userId"] as String?;
        final isTyping = data["isTyping"] as bool? ?? true;
        if (convId == null || userId == null) return;
        for (final h in List<TypingHandler>.from(_typingHandlers)) {
          h(convId, userId, isTyping);
        }
      });
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }

  void joinConversation(String conversationId) {
    _socket?.emit("join_conversation", {"conversationId": conversationId});
  }

  void leaveConversation(String conversationId) {
    _socket?.emit("leave_conversation", {"conversationId": conversationId});
  }

  void sendTyping(String conversationId, {required bool isTyping}) {
    _socket?.emit("typing", {"conversationId": conversationId, "isTyping": isTyping});
  }

  void addMessageListener(MessageHandler handler) => _messageHandlers.add(handler);
  void removeMessageListener(MessageHandler handler) => _messageHandlers.remove(handler);
  void addTypingListener(TypingHandler handler) => _typingHandlers.add(handler);
  void removeTypingListener(TypingHandler handler) => _typingHandlers.remove(handler);

  ChatMessage _parseMessage(Map<String, dynamic> j) {
    return ChatMessage(
      id: j["id"] as String,
      conversationId: j["conversationId"] as String,
      senderId: j["senderId"] as String,
      senderName: (j["senderName"] as String?) ?? "Member",
      content: (j["content"] as String?) ?? "",
      createdAt: DateTime.parse(j["createdAt"] as String),
      isE2ee: j["isE2ee"] as bool? ?? false,
      ciphertextB64: j["ciphertextB64"] as String?,
      nonceB64: j["nonceB64"] as String?,
    );
  }
}

final chatSocketServiceProvider = Provider<ChatSocketService>((ref) {
  final svc = ChatSocketService(ref.read(secureTokenStorageProvider));
  ref.onDispose(svc.disconnect);
  return svc;
});
