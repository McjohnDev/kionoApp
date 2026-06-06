import "package:flutter/material.dart";
import "package:flutter_riverpod/flutter_riverpod.dart";
import "package:go_router/go_router.dart";

import "../../core/crypto/message_e2ee_service.dart";
import "../../core/network/messages_api.dart";
import "../feed/faithlink_palette.dart";

Future<void> startDirectChat(
  BuildContext context,
  WidgetRef ref, {
  required String participantUserId,
  required String displayName,
}) async {
  try {
    await ref.read(messageE2eeServiceProvider).ensureKeysRegistered();
    final conv = await ref.read(messagesApiProvider).createDirect(participantUserId);
    if (!context.mounted) return;
    context.push(
      "/chat/${conv.id}?title=${Uri.encodeComponent(displayName)}&peer=${Uri.encodeComponent(participantUserId)}",
    );
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Could not start chat: $e")),
      );
    }
  }
}

class NewMessageSheet extends ConsumerWidget {
  const NewMessageSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: ref.read(messagesApiProvider).listDirectoryUsers(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(32),
            child: Center(child: CircularProgressIndicator(color: FaithlinkPalette.green)),
          );
        }
        final users = snap.data ?? [];
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text("New message", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
              ),
              if (users.isEmpty)
                const Padding(padding: EdgeInsets.all(24), child: Text("No other members yet."))
              else
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: users.length,
                    itemBuilder: (context, i) {
                      final u = users[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: FaithlinkPalette.greenLight,
                          child: Text(
                            (u.displayName.isNotEmpty ? u.displayName[0] : "?").toUpperCase(),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                          ),
                        ),
                        title: Text(u.displayName),
                        subtitle: u.username != null ? Text("@${u.username}") : null,
                        onTap: () {
                          Navigator.pop(context);
                          startDirectChat(context, ref, participantUserId: u.id, displayName: u.displayName);
                        },
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
