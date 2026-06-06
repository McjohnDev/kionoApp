import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";
import { FriendRequestRecord, NotificationRecord } from "../common/types";
import { siblingLabel } from "../common/fellowship-labels";
import * as userStore from "../auth/user-store";
import { dispatchPushForNotification } from "../push/push-dispatch";

export async function createNotification(input: {
  userId: string;
  type: NotificationRecord["type"];
  actorId?: string;
  actorName?: string;
  targetId?: string;
  body?: string;
}): Promise<NotificationRecord> {
  const id = uuid();
  const now = new Date().toISOString();
  const record: NotificationRecord = {
    id,
    userId: input.userId,
    type: input.type,
    actorId: input.actorId,
    actorName: input.actorName,
    targetId: input.targetId,
    body: input.body,
    createdAt: now,
  };

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO notifications (id, user_id, type, actor_id, actor_name, target_id, body, created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
      [
        id,
        input.userId,
        input.type,
        input.actorId ?? null,
        input.actorName ?? null,
        input.targetId ?? null,
        input.body ?? null,
        now,
      ],
    );
  } else {
    const list = db.notificationsByUserId.get(input.userId) ?? [];
    list.unshift(record);
    db.notificationsByUserId.set(input.userId, list);
  }

  void dispatchPushForNotification(record).catch((err) => {
    console.warn("[push] dispatch failed:", err);
  });

  return record;
}

export async function listNotifications(
  userId: string,
  limit = 50,
  since?: string,
): Promise<NotificationRecord[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, user_id, type, actor_id, actor_name, target_id, body, read_at, created_at
       FROM notifications
       WHERE user_id = $1
         AND ($3::timestamptz IS NULL OR created_at > $3)
       ORDER BY created_at DESC LIMIT $2`,
      [userId, limit, since ?? null],
    );
    return res.rows.map((r) => ({
      id: r.id,
      userId: r.user_id,
      type: r.type,
      actorId: r.actor_id ?? undefined,
      actorName: r.actor_name ?? undefined,
      targetId: r.target_id ?? undefined,
      body: r.body ?? undefined,
      readAt: r.read_at ? new Date(r.read_at).toISOString() : undefined,
      createdAt: new Date(r.created_at).toISOString(),
    }));
  }
  let list = db.notificationsByUserId.get(userId) ?? [];
  if (since) {
    const sinceMs = new Date(since).getTime();
    list = list.filter((n) => new Date(n.createdAt).getTime() > sinceMs);
  }
  return list.slice(0, limit);
}

/** Remove prior reaction notifications from same actor on same post (dedupe on re-react). */
export async function clearActorPostReactionNotifications(
  postAuthorId: string,
  postId: string,
  actorId: string,
): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `DELETE FROM notifications
       WHERE user_id = $1 AND type = 'post_reaction' AND target_id = $2 AND actor_id = $3`,
      [postAuthorId, postId, actorId],
    );
    return;
  }
  const list = db.notificationsByUserId.get(postAuthorId) ?? [];
  db.notificationsByUserId.set(
    postAuthorId,
    list.filter(
      (n) =>
        !(n.type === "post_reaction" && n.targetId === postId && n.actorId === actorId),
    ),
  );
}

export async function notifyFollowersNewPost(
  authorId: string,
  authorName: string,
  postId: string,
  visibility: "public" | "friends" | "private",
): Promise<void> {
  if (visibility === "private") return;
  const followers = await listFollowerIds(authorId);
  const preview = `${authorName} shared a new post`;
  for (const followerId of followers) {
    if (followerId === authorId) continue;
    await createNotification({
      userId: followerId,
      type: "new_post",
      actorId: authorId,
      actorName: authorName,
      targetId: postId,
      body: preview,
    });
  }
}

export async function countUnreadNotifications(userId: string): Promise<number> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT COUNT(*)::int AS c FROM notifications WHERE user_id = $1 AND read_at IS NULL`,
      [userId],
    );
    return Number(res.rows[0]?.c ?? 0);
  }
  return (db.notificationsByUserId.get(userId) ?? []).filter((n) => !n.readAt).length;
}

export async function markNotificationRead(notificationId: string, userId: string): Promise<boolean> {
  const now = new Date().toISOString();
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `UPDATE notifications SET read_at = $1 WHERE id = $2 AND user_id = $3 AND read_at IS NULL`,
      [now, notificationId, userId],
    );
    return (res.rowCount ?? 0) > 0;
  }
  const list = db.notificationsByUserId.get(userId) ?? [];
  const idx = list.findIndex((n) => n.id === notificationId);
  if (idx < 0) return false;
  list[idx] = { ...list[idx], readAt: now };
  db.notificationsByUserId.set(userId, list);
  return true;
}

export async function markAllNotificationsRead(userId: string): Promise<void> {
  const now = new Date().toISOString();
  const pool = getPool();
  if (pool) {
    await pool.query(`UPDATE notifications SET read_at = $1 WHERE user_id = $2 AND read_at IS NULL`, [
      now,
      userId,
    ]);
    return;
  }
  const list = db.notificationsByUserId.get(userId) ?? [];
  db.notificationsByUserId.set(
    userId,
    list.map((n) => (n.readAt ? n : { ...n, readAt: now })),
  );
}

export async function sendFriendRequest(
  fromUserId: string,
  toUserId: string,
  fromName: string,
): Promise<FriendRequestRecord> {
  if (fromUserId === toUserId) throw new Error("cannot_request_self");

  const existing = await findFriendRequestBetween(fromUserId, toUserId);
  if (existing?.status === "pending") throw new Error("request_already_pending");
  if (existing?.status === "accepted") throw new Error("already_friends");

  const id = uuid();
  const now = new Date().toISOString();
  const record: FriendRequestRecord = {
    id,
    fromUserId,
    toUserId,
    status: "pending",
    createdAt: now,
    updatedAt: now,
  };

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO friend_requests (id, from_user_id, to_user_id, status, created_at, updated_at)
       VALUES ($1,$2,$3,'pending',$4,$4)`,
      [id, fromUserId, toUserId, now],
    );
  } else {
    db.friendRequestsById.set(id, record);
  }

  const fromUser = await userStore.getUserById(fromUserId);
  const label = siblingLabel(fromUser?.gender);
  await createNotification({
    userId: toUserId,
    type: "friend_request",
    actorId: fromUserId,
    actorName: fromName,
    targetId: id,
    body: `${label} ${fromName} sent you a connection request`,
  });

  return record;
}

async function findFriendRequestBetween(
  a: string,
  b: string,
): Promise<FriendRequestRecord | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, from_user_id, to_user_id, status, created_at, updated_at
       FROM friend_requests
       WHERE (from_user_id = $1 AND to_user_id = $2) OR (from_user_id = $2 AND to_user_id = $1)
       ORDER BY created_at DESC LIMIT 1`,
      [a, b],
    );
    const r = res.rows[0];
    if (!r) return null;
    return {
      id: r.id,
      fromUserId: r.from_user_id,
      toUserId: r.to_user_id,
      status: r.status,
      createdAt: new Date(r.created_at).toISOString(),
      updatedAt: new Date(r.updated_at).toISOString(),
    };
  }
  for (const req of db.friendRequestsById.values()) {
    if (
      (req.fromUserId === a && req.toUserId === b) ||
      (req.fromUserId === b && req.toUserId === a)
    ) {
      return req;
    }
  }
  return null;
}

export async function listIncomingFriendRequests(userId: string): Promise<
  Array<FriendRequestRecord & { fromName?: string }>
> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT fr.id, fr.from_user_id, fr.to_user_id, fr.status, fr.created_at, fr.updated_at,
              u.username, u.phone
       FROM friend_requests fr
       LEFT JOIN users u ON u.id = fr.from_user_id
       WHERE fr.to_user_id = $1 AND fr.status = 'pending'
       ORDER BY fr.created_at DESC`,
      [userId],
    );
    return res.rows.map((r) => ({
      id: r.id,
      fromUserId: r.from_user_id,
      toUserId: r.to_user_id,
      status: r.status,
      createdAt: new Date(r.created_at).toISOString(),
      updatedAt: new Date(r.updated_at).toISOString(),
      fromName: r.username ?? r.phone ?? "Member",
    }));
  }
  return [...db.friendRequestsById.values()]
    .filter((r) => r.toUserId === userId && r.status === "pending")
    .map((r) => ({ ...r, fromName: "Member" }));
}

export async function respondFriendRequest(
  requestId: string,
  userId: string,
  accept: boolean,
  responderName: string,
): Promise<FriendRequestRecord> {
  const pool = getPool();
  let req: FriendRequestRecord | undefined;

  if (pool) {
    const res = await pool.query(
      `SELECT id, from_user_id, to_user_id, status, created_at, updated_at
       FROM friend_requests WHERE id = $1`,
      [requestId],
    );
    const r = res.rows[0];
    if (!r) throw new Error("request_not_found");
    req = {
      id: r.id,
      fromUserId: r.from_user_id,
      toUserId: r.to_user_id,
      status: r.status,
      createdAt: new Date(r.created_at).toISOString(),
      updatedAt: new Date(r.updated_at).toISOString(),
    };
  } else {
    req = db.friendRequestsById.get(requestId);
  }

  if (!req) throw new Error("request_not_found");
  if (req.toUserId !== userId) throw new Error("forbidden");
  if (req.status !== "pending") throw new Error("request_not_pending");

  const status = accept ? "accepted" : "declined";
  const now = new Date().toISOString();
  const updated = { ...req, status, updatedAt: now } as FriendRequestRecord;

  if (pool) {
    await pool.query(`UPDATE friend_requests SET status = $1, updated_at = $2 WHERE id = $3`, [
      status,
      now,
      requestId,
    ]);
  } else {
    db.friendRequestsById.set(requestId, updated);
  }

  if (accept) {
    await followUser(userId, req.fromUserId);
    await followUser(req.fromUserId, userId);
    const responder = await userStore.getUserById(userId);
    const label = siblingLabel(responder?.gender);
    await createNotification({
      userId: req.fromUserId,
      type: "friend_accepted",
      actorId: userId,
      actorName: responderName,
      targetId: requestId,
      body: `${label} ${responderName} accepted your connection request`,
    });
  }

  return updated;
}

export async function followUser(followerId: string, followingId: string): Promise<void> {
  if (followerId === followingId) throw new Error("cannot_follow_self");
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO follows (follower_id, following_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`,
      [followerId, followingId],
    );
    return;
  }
  const set = db.followsByFollower.get(followerId) ?? new Set<string>();
  set.add(followingId);
  db.followsByFollower.set(followerId, set);
}

export async function unfollowUser(followerId: string, followingId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(`DELETE FROM follows WHERE follower_id = $1 AND following_id = $2`, [
      followerId,
      followingId,
    ]);
    return;
  }
  const set = db.followsByFollower.get(followerId);
  set?.delete(followingId);
}

export async function isFollowing(followerId: string, followingId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT 1 FROM follows WHERE follower_id = $1 AND following_id = $2 LIMIT 1`,
      [followerId, followingId],
    );
    return res.rows.length > 0;
  }
  return db.followsByFollower.get(followerId)?.has(followingId) ?? false;
}

export async function listFollowingIds(userId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT following_id FROM follows WHERE follower_id = $1 ORDER BY created_at DESC`,
      [userId],
    );
    return res.rows.map((r) => r.following_id as string);
  }
  return [...(db.followsByFollower.get(userId) ?? [])];
}

export async function listFollowerIds(userId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT follower_id FROM follows WHERE following_id = $1 ORDER BY created_at DESC`,
      [userId],
    );
    return res.rows.map((r) => r.follower_id as string);
  }
  const ids: string[] = [];
  for (const [followerId, following] of db.followsByFollower.entries()) {
    if (following.has(userId)) ids.push(followerId);
  }
  return ids;
}

export async function listFollowingUsers(userId: string): Promise<
  Array<{ id: string; username?: string; phone?: string; avatarUrl?: string }>
> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT u.id, u.username, u.phone, u.avatar_url
       FROM follows f
       JOIN users u ON u.id = f.following_id
       WHERE f.follower_id = $1
       ORDER BY f.created_at DESC`,
      [userId],
    );
    return res.rows.map((r) => ({
      id: r.id,
      username: r.username ?? undefined,
      phone: r.phone ?? undefined,
      avatarUrl: r.avatar_url ?? undefined,
    }));
  }
  const ids = await listFollowingIds(userId);
  return ids.map((id) => ({ id }));
}

export async function countFollowing(userId: string): Promise<number> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT COUNT(*)::int AS c FROM follows WHERE follower_id = $1`,
      [userId],
    );
    return Number(res.rows[0]?.c ?? 0);
  }
  return db.followsByFollower.get(userId)?.size ?? 0;
}

export async function countFollowers(userId: string): Promise<number> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT COUNT(*)::int AS c FROM follows WHERE following_id = $1`,
      [userId],
    );
    return Number(res.rows[0]?.c ?? 0);
  }
  let count = 0;
  for (const following of db.followsByFollower.values()) {
    if (following.has(userId)) count++;
  }
  return count;
}

export async function listFollowerUsers(userId: string): Promise<
  Array<{ id: string; username?: string; phone?: string; avatarUrl?: string }>
> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT u.id, u.username, u.phone, u.avatar_url
       FROM follows f
       JOIN users u ON u.id = f.follower_id
       WHERE f.following_id = $1
       ORDER BY f.created_at DESC`,
      [userId],
    );
    return res.rows.map((r) => ({
      id: r.id,
      username: r.username ?? undefined,
      phone: r.phone ?? undefined,
      avatarUrl: r.avatar_url ?? undefined,
    }));
  }
  const ids = await listFollowerIds(userId);
  return ids.map((id) => ({ id }));
}
