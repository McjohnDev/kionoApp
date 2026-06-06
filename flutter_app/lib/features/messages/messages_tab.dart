import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/network/messages_api.dart";
import "../../core/state/app_session.dart";
import "../feed/faithlink_palette.dart";
import "messages_controller.dart";
import "start_chat.dart";

class MessagesTab extends ConsumerWidget {
  const MessagesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(messagesControllerProvider);
    final me = ref.watch(appSessionProvider).user?.id;

    return RefreshIndicator(
      color: FaithlinkPalette.green,
      onRefresh: () => ref.read(messagesControllerProvider.notifier).load(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      "Messages",
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: FaithlinkPalette.text),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, color: FaithlinkPalette.green),
                    tooltip: "New message",
                    onPressed: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) => const NewMessageSheet(),
                      );
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: FaithlinkPalette.text2),
                    onPressed: () => ref.read(messagesControllerProvider.notifier).load(),
                  ),
                ],
              ),
            ),
          ),
          if (state.isLoading && state.conversations.isEmpty)
            const SliverFillRemaining(
              child: Center(child: CircularProgressIndicator(color: FaithlinkPalette.green)),
            )
          else if (state.conversations.isEmpty)
            SliverFillRemaining(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.chat_bubble_outline, size: 48, color: FaithlinkPalette.text3),
                      const SizedBox(height: 12),
                      Text(
                        state.errorMessage ?? "No conversations yet.\nStart a chat from someone's profile.",
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: FaithlinkPalette.text2, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final c = state.conversations[index];
                  final title = _displayTitle(c, me);
                  final preview = c.lastMessage?.isE2ee == true
                      ? "🔒 Encrypted message"
                      : (c.lastMessage?.content ?? "No messages yet");
                  final peer = _peerId(c, me);
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: FaithlinkPalette.greenLight,
                      child: Text(
                        title.isNotEmpty ? title[0].toUpperCase() : "?",
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                      ),
                    ),
                    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: Text(
                      preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: FaithlinkPalette.text3),
                    ),
                    onTap: () {
                      final peerQ = peer.isNotEmpty ? "&peer=${Uri.encodeComponent(peer)}" : "";
                      context.push(
                        "/chat/${c.id}?title=${Uri.encodeComponent(title)}$peerQ",
                      );
                    },
                  );
                },
                childCount: state.conversations.length,
              ),
            ),
        ],
      ),
    );
  }

  String _displayTitle(ConversationSummary c, String? myId) {
    if (c.title.isNotEmpty && c.title != "Chat") return c.title;
    if (myId == null) return c.title;
    for (final id in c.memberIds) {
      if (id != myId) return c.title.isNotEmpty ? c.title : "Conversation";
    }
    return c.title;
  }

  String _peerId(ConversationSummary c, String? myId) {
    if (myId == null) return "";
    for (final id in c.memberIds) {
      if (id != myId) return id;
    }
    return "";
  }
}
