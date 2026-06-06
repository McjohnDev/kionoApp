import "dart:async";

import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";

import "../../core/crypto/message_e2ee_service.dart";
import "../../core/network/chat_socket_service.dart";
import "../../core/network/messages_api.dart";
import "../../core/state/app_session.dart";
import "../feed/faithlink_palette.dart";
import "messages_controller.dart";

class ChatScreen extends ConsumerStatefulWidget {
  const ChatScreen({
    super.key,
    required this.conversationId,
    required this.title,
    this.peerUserId,
  });

  final String conversationId;
  final String title;
  final String? peerUserId;

  @override
  ConsumerState<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends ConsumerState<ChatScreen> {
  final _input = TextEditingController();
  final List<ChatMessage> _messages = [];
  final Map<String, String> _decrypted = {};
  bool _loading = true;
  bool _sending = false;
  String? _typingUserId;
  Timer? _typingTimer;

  MessageHandler? _socketHandler;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final socket = ref.read(chatSocketServiceProvider);
    await ref.read(messageE2eeServiceProvider).ensureKeysRegistered();
    await socket.connect();
    socket.joinConversation(widget.conversationId);

    _socketHandler = (msg) {
      if (msg.conversationId != widget.conversationId) return;
      if (_messages.any((m) => m.id == msg.id)) return;
      setState(() => _messages.add(msg));
      _decryptMessage(msg);
      ref.read(messagesControllerProvider.notifier).load();
    };
    socket.addMessageListener(_socketHandler!);
    socket.addTypingListener(_onTyping);

    await _load();
  }

  void _onTyping(String conversationId, String userId, bool isTyping) {
    if (conversationId != widget.conversationId) return;
    final me = ref.read(appSessionProvider).user?.id;
    if (userId == me) return;
    setState(() => _typingUserId = isTyping ? userId : null);
  }

  @override
  void dispose() {
    final socket = ref.read(chatSocketServiceProvider);
    if (_socketHandler != null) socket.removeMessageListener(_socketHandler!);
    socket.removeTypingListener(_onTyping);
    socket.leaveConversation(widget.conversationId);
    _typingTimer?.cancel();
    _input.dispose();
    super.dispose();
  }

  String? get _peerId {
    if (widget.peerUserId != null) return widget.peerUserId;
    final me = ref.read(appSessionProvider).user?.id;
    // fallback: unknown peer until directory provides id
    return null;
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final msgs = await ref.read(messagesApiProvider).listMessages(widget.conversationId);
      _messages
        ..clear()
        ..addAll(msgs);
      for (final m in msgs) {
        await _decryptMessage(m);
      }
      if (mounted) setState(() {});
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decryptMessage(ChatMessage m) async {
    final peer = _peerId;
    final me = ref.read(appSessionProvider).user?.id;
    if (!m.isE2ee || peer == null || me == null) return;
    try {
      final clear = await ref.read(messageE2eeServiceProvider).decryptMessage(
            message: m,
            conversationId: widget.conversationId,
            myUserId: me,
            otherUserId: peer,
          );
      _decrypted[m.id] = clear;
      if (mounted) setState(() {});
    } catch (_) {
      _decrypted[m.id] = "🔒 Unable to decrypt";
      if (mounted) setState(() {});
    }
  }

  String _displayText(ChatMessage m) {
    if (m.isE2ee) return _decrypted[m.id] ?? m.plaintextPreview ?? "🔒 Encrypted…";
    return m.content;
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (text.isEmpty || _sending) return;
    final peer = _peerId;
    final me = ref.read(appSessionProvider).user?.id;
    setState(() => _sending = true);
    _input.clear();
    ref.read(chatSocketServiceProvider).sendTyping(widget.conversationId, isTyping: false);

    try {
      ChatMessage msg;
      if (peer != null && me != null) {
        final enc = await ref.read(messageE2eeServiceProvider).encryptForConversation(
              conversationId: widget.conversationId,
              myUserId: me,
              otherUserId: peer,
              plaintext: text,
            );
        msg = await ref.read(messagesApiProvider).sendEncryptedMessage(
              widget.conversationId,
              ciphertextB64: enc.ciphertextB64,
              nonceB64: enc.nonceB64,
            );
        _decrypted[msg.id] = text;
      } else {
        msg = await ref.read(messagesApiProvider).sendMessage(widget.conversationId, text);
      }
      if (!_messages.any((m) => m.id == msg.id)) {
        setState(() => _messages.add(msg));
      }
      ref.read(messagesControllerProvider.notifier).load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Send failed: $e")));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _onInputChanged(String _) {
    ref.read(chatSocketServiceProvider).sendTyping(widget.conversationId, isTyping: true);
    _typingTimer?.cancel();
    _typingTimer = Timer(const Duration(seconds: 2), () {
      ref.read(chatSocketServiceProvider).sendTyping(widget.conversationId, isTyping: false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(appSessionProvider).user?.id;

    return Scaffold(
      backgroundColor: FaithlinkPalette.bg,
      appBar: AppBar(
        backgroundColor: FaithlinkPalette.card,
        foregroundColor: FaithlinkPalette.text,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            const Text("End-to-end encrypted", style: TextStyle(fontSize: 10, color: FaithlinkPalette.greenLight)),
          ],
        ),
      ),
      body: Column(
        children: [
          if (_typingUserId != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text("Typing…", style: TextStyle(fontSize: 11, color: FaithlinkPalette.text3)),
            ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator(color: FaithlinkPalette.green))
                : _messages.isEmpty
                    ? const Center(child: Text("Say hello", style: TextStyle(color: FaithlinkPalette.text3)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(14),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final mine = m.senderId == me;
                          return Align(
                            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                            child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
                              decoration: BoxDecoration(
                                color: mine ? FaithlinkPalette.green : FaithlinkPalette.card,
                                borderRadius: BorderRadius.circular(12),
                                border: mine ? null : Border.all(color: FaithlinkPalette.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (!mine)
                                    Text(
                                      m.senderName,
                                      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: FaithlinkPalette.text2),
                                    ),
                                  Text(
                                    _displayText(m),
                                    style: TextStyle(fontSize: 13, color: mine ? Colors.white : FaithlinkPalette.text, height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
          ),
          Container(
            color: FaithlinkPalette.card,
            padding: EdgeInsets.fromLTRB(12, 8, 12, 8 + MediaQuery.of(context).padding.bottom),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    onChanged: _onInputChanged,
                    decoration: InputDecoration(
                      hintText: "Encrypted message…",
                      filled: true,
                      fillColor: FaithlinkPalette.bg,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: FaithlinkPalette.green,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _sending ? null : _send,
                    child: const SizedBox(
                      width: 44,
                      height: 44,
                      child: Icon(Icons.lock_outline, color: Colors.white, size: 20),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
