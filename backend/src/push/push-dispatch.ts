import { NotificationRecord } from "../common/types";
import { getNotificationPreferences } from "../auth/user-store";
import { sendPushToUser } from "./fcm-service";

function routeForNotification(n: NotificationRecord): string | undefined {
  const targetId = n.targetId;
  if (!targetId && n.type !== "mention") return undefined;

  switch (n.type) {
    case "new_comment":
    case "new_post":
    case "post_reaction":
    case "post_prayer":
    case "group_post":
    case "mention":
      return targetId ? `koino://post/${targetId}` : undefined;
    case "friend_request":
    case "friend_accepted":
      return n.actorId ? `koino://user/${n.actorId}` : undefined;
    case "group_join":
      return targetId ? `koino://group/${targetId}` : undefined;
    default:
      return undefined;
  }
}

function titleForNotification(n: NotificationRecord): string {
  switch (n.type) {
    case "new_comment":
      return "New comment";
    case "mention":
      return "You were mentioned";
    case "friend_request":
      return "Follow request";
    case "friend_accepted":
      return "New follower";
    case "new_post":
      return "New post";
    case "post_reaction":
      return "Post reaction";
    case "post_prayer":
      return "Prayer for your post";
    case "group_post":
      return "New group post";
    case "group_join":
      return "Group activity";
    default:
      return "KoinoApp";
  }
}

function bodyForNotification(n: NotificationRecord): string {
  if (n.body?.trim()) return n.body.trim();
  const actor = n.actorName ?? "Someone";
  switch (n.type) {
    case "new_comment":
      return `${actor} commented on your post`;
    case "mention":
      return `${actor} mentioned you in a comment`;
    case "friend_request":
      return `${actor} wants to connect`;
    case "friend_accepted":
      return `${actor} is now following you`;
    case "new_post":
      return `${actor} shared a new post`;
    case "post_reaction":
      return `${actor} reacted to your post`;
    case "post_prayer":
      return `${actor} prayed for your post`;
    case "group_post":
      return `${actor} posted in your group`;
    case "group_join":
      return `${actor} joined your group`;
    default:
      return "You have a new notification";
  }
}

function isPushAllowedForType(
  type: NotificationRecord["type"],
  prefs: Awaited<ReturnType<typeof getNotificationPreferences>>,
): boolean {
  if (!prefs.pushEnabled) return false;
  switch (type) {
    case "new_comment":
    case "mention":
      return prefs.pushComments;
    case "post_reaction":
    case "post_prayer":
      return prefs.pushReactions;
    case "friend_request":
    case "friend_accepted":
      return prefs.pushSocial;
    case "group_post":
    case "group_join":
      return prefs.pushGroups;
    case "new_post":
      return prefs.pushPosts;
    default:
      return true;
  }
}

export async function dispatchPushForNotification(notification: NotificationRecord): Promise<void> {
  const prefs = await getNotificationPreferences(notification.userId);
  if (!isPushAllowedForType(notification.type, prefs)) return;

  const route = routeForNotification(notification);
  const data: Record<string, string> = {
    notificationId: notification.id,
    type: notification.type,
  };
  if (notification.targetId) data.targetId = notification.targetId;
  if (notification.actorId) data.actorId = notification.actorId;
  if (route) data.route = route;

  await sendPushToUser(notification.userId, {
    title: titleForNotification(notification),
    body: bodyForNotification(notification),
    data,
  });
}
