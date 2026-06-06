import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/network/social_api.dart';
import 'faithlink_palette.dart';
import 'notifications_controller.dart';

Future<void> showNotificationsSheet(BuildContext context, WidgetRef ref) async {
  await ref.read(notificationsControllerProvider.notifier).refresh();
  if (!context.mounted) return;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const _NotificationsSheet(),
  );
}

class _NotificationsSheet extends ConsumerWidget {
  const _NotificationsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(notificationsControllerProvider);
    final notifier = ref.read(notificationsControllerProvider.notifier);
    final groups = _groupByTime(state.notifications);

    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: FaithlinkPalette.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
                child: Row(
                  children: [
                    const Text(
                      'Notifications',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: FaithlinkPalette.text,
                      ),
                    ),
                    if (state.unreadCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: FaithlinkPalette.red,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '${state.unreadCount}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    if (state.unreadCount > 0)
                      TextButton(
                        onPressed: () => notifier.markAllRead(),
                        child: const Text('Mark all read'),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: state.isLoading && state.notifications.isEmpty
                    ? const Center(
                        child: CircularProgressIndicator(color: FaithlinkPalette.greenLight),
                      )
                    : state.notifications.isEmpty
                        ? const Center(
                            child: Text(
                              'No notifications yet',
                              style: TextStyle(color: FaithlinkPalette.text3),
                            ),
                          )
                        : ListView(
                            controller: scrollController,
                            children: [
                              for (final group in groups) ...[
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                                  child: Text(
                                    group.label,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: FaithlinkPalette.text2,
                                    ),
                                  ),
                                ),
                                for (final n in group.items)
                                  _NotificationTile(notification: n),
                              ],
                            ],
                          ),
              ),
            ],
          ),
        );
      },
    );
  }

  static List<({String label, List<AppNotification> items})> _groupByTime(
    List<AppNotification> notifications,
  ) {
    final now = DateTime.now();
    final today = <AppNotification>[];
    final yesterday = <AppNotification>[];
    final earlier = <AppNotification>[];

    for (final n in notifications) {
      final diff = now.difference(n.createdAt);
      if (diff.inHours < 24 && now.day == n.createdAt.day) {
        today.add(n);
      } else if (diff.inHours < 48) {
        yesterday.add(n);
      } else {
        earlier.add(n);
      }
    }

    final out = <({String label, List<AppNotification> items})>[];
    if (today.isNotEmpty) out.add((label: 'Today', items: today));
    if (yesterday.isNotEmpty) out.add((label: 'Yesterday', items: yesterday));
    if (earlier.isNotEmpty) out.add((label: 'Earlier', items: earlier));
    return out;
  }
}

class _NotificationTile extends ConsumerWidget {
  const _NotificationTile({required this.notification});
  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(notificationsControllerProvider.notifier);
    final icon = _iconForType(notification.type);
    final color = _colorForType(notification.type);
    final title = _titleFor(notification);

    return Material(
      color: notification.isUnread
          ? FaithlinkPalette.greenPale.withValues(alpha: 0.35)
          : Colors.transparent,
      child: InkWell(
        onTap: () async {
          await notifier.markRead(notification.id);
          if (!context.mounted) return;
          if (notification.type == 'friend_request' && notification.actorId != null) {
            Navigator.pop(context);
            context.push('/user/${notification.actorId}');
            return;
          }
          if (notification.type == 'group_join' && notification.targetId != null) {
            Navigator.pop(context);
            context.push('/group/${notification.targetId}');
            return;
          }
          final postTypes = {'new_comment', 'mention', 'post_reaction', 'post_prayer', 'new_post', 'group_post'};
          if (postTypes.contains(notification.type) && notification.targetId != null) {
            Navigator.pop(context);
            context.push('/post/${notification.targetId}');
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: notification.isUnread ? FontWeight.w700 : FontWeight.w500,
                        color: FaithlinkPalette.text,
                      ),
                    ),
                    if (notification.body != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        notification.body!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: FaithlinkPalette.text2),
                      ),
                    ],
                    const SizedBox(height: 4),
                    Text(
                      _formatTime(notification.createdAt),
                      style: const TextStyle(fontSize: 11, color: FaithlinkPalette.text3),
                    ),
                    if (notification.type == 'friend_request' && notification.actorId != null) ...[
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: () => notifier.followFromNotification(
                          actorId: notification.actorId!,
                          requestId: notification.targetId,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: FaithlinkPalette.greenLight,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: const Text('Connect'),
                      ),
                    ],
                  ],
                ),
              ),
              if (notification.isUnread)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 6),
                  decoration: const BoxDecoration(
                    color: FaithlinkPalette.greenLight,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static IconData _iconForType(String type) {
    switch (type) {
      case 'friend_request':
      case 'friend_accepted':
        return Icons.person_add_alt_1_rounded;
      case 'new_comment':
      case 'mention':
        return Icons.chat_bubble_outline_rounded;
      case 'post_reaction':
        return Icons.volunteer_activism_rounded;
      case 'post_prayer':
        return Icons.volunteer_activism_rounded;
      case 'new_post':
      case 'group_post':
        return Icons.article_outlined;
      case 'group_join':
        return Icons.groups_2;
      default:
        return Icons.notifications_outlined;
    }
  }

  static Color _colorForType(String type) {
    switch (type) {
      case 'friend_request':
        return FaithlinkPalette.blue;
      case 'friend_accepted':
        return FaithlinkPalette.greenLight;
      case 'new_comment':
      case 'mention':
        return FaithlinkPalette.purple;
      case 'post_reaction':
        return FaithlinkPalette.greenLight;
      case 'post_prayer':
        return FaithlinkPalette.gold;
      case 'new_post':
      case 'group_post':
        return FaithlinkPalette.blue;
      case 'group_join':
        return FaithlinkPalette.purple;
      default:
        return FaithlinkPalette.gold;
    }
  }

  static String _titleFor(AppNotification n) {
    final name = n.actorName ?? 'Someone';
    switch (n.type) {
      case 'friend_request':
        return '$name wants to connect';
      case 'friend_accepted':
        return '$name accepted your request';
      case 'new_comment':
        return '$name commented on your post';
      case 'mention':
        return '$name mentioned you';
      case 'post_reaction':
        return n.body ?? '$name reacted to your post';
      case 'post_prayer':
        return n.body ?? '$name joined in prayer on your post';
      case 'new_post':
        return '$name shared a new post';
      case 'group_post':
        return n.body ?? '$name shared in a group';
      case 'group_join':
        return n.body ?? '$name joined your group';
      default:
        return 'New activity';
    }
  }

  static String _formatTime(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'Just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    return '${d.inDays}d ago';
  }
}
