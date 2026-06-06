import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";
import { CommentRecord, PostRecord } from "../common/types";
import {
  emptyReactionCounts,
  ListPostsOptions,
  PostType,
  ReactionCounts,
  ReactionType,
  ReportResult,
  VALID_REACTIONS,
} from "./feed-types";
import { pushAuthEvent, getUserByUsername } from "../auth/user-store";
import {
  clearActorPostReactionNotifications,
  createNotification,
  isFollowing,
  listFollowingIds,
  notifyFollowersNewPost,
} from "../social/social-store";
import { getGroupName, isGroupMember, listGroupMemberIds, listMemberGroupIds } from "../groups/groups-store";

function parseMentions(content: string): string[] {
  const matches = content.match(/@([a-zA-Z0-9_]{2,30})/g) ?? [];
  const seen = new Set<string>();
  for (const m of matches) {
    seen.add(m.slice(1).toLowerCase());
  }
  return [...seen];
}

export interface ModerationCaseRecord {
  id: string;
  reporterUserId: string;
  targetType: string;
  targetId: string;
  reason: string;
  details?: string;
  status: string;
  createdAt: string;
  updatedAt: string;
}

export interface PostReactionSnapshot {
  counts: ReactionCounts;
  myReaction: ReactionType | null;
  prayerJoinCount: number;
  joinedPrayerByMe: boolean;
}

function rowToPost(r: Record<string, unknown>): PostRecord {
  return {
    id: r.id as string,
    authorId: r.author_id as string,
    authorName: r.author_name as string,
    content: r.content as string,
    createdAt: new Date(r.created_at as string).toISOString(),
    likeCount: 0,
    postType: (r.post_type as PostRecord["postType"]) ?? "text",
    prayerCount: Number(r.prayer_count ?? 0),
    imageUrl: (r.image_url as string) ?? undefined,
    visibility: (r.visibility as PostRecord["visibility"]) ?? "public",
    authorAvatarUrl: (r.author_avatar_url as string) ?? undefined,
    scriptureRef: (r.scripture_ref as string) ?? undefined,
    commentCount: Number(r.comment_count ?? 0),
    groupId: (r.group_id as string) ?? undefined,
    groupName: (r.group_name as string) ?? undefined,
  };
}

function memoryReactionSnapshot(postId: string, viewerId?: string): PostReactionSnapshot {
  const reactions = db.reactionsByPostId.get(postId) ?? new Map<string, string>();
  const counts = emptyReactionCounts();
  for (const type of reactions.values()) {
    if (type in counts) {
      counts[type as keyof ReactionCounts] += 1;
    }
  }
  const myReaction = viewerId && reactions.has(viewerId)
    ? (reactions.get(viewerId) as ReactionType)
    : null;
  const prayerJoinCount = db.prayerJoinsByPostId.get(postId)?.size ?? 0;
  const joinedPrayerByMe = viewerId
    ? (db.prayerJoinsByPostId.get(postId)?.has(viewerId) ?? false)
    : false;
  return { counts, myReaction, prayerJoinCount, joinedPrayerByMe };
}

function syncLegacyLikeCount(post: PostRecord, counts: ReactionCounts): void {
  post.likeCount = counts.amen + counts.like;
  if (post.postType === "prayer_request") {
    const joins = db.prayerJoinsByPostId.get(post.id)?.size;
    if (joins !== undefined) post.prayerCount = joins;
  }
}

export async function createPost(
  userId: string,
  authorName: string,
  content: string,
  postType: PostType = "text",
  imageUrl?: string,
  visibility: "public" | "friends" | "private" = "public",
  authorAvatarUrl?: string,
  scriptureRef?: string,
  groupId?: string,
): Promise<PostRecord> {
  if (groupId && !(await isGroupMember(groupId, userId))) {
    throw new Error("not_group_member");
  }
  const groupName = groupId ? await getGroupName(groupId) : undefined;
  const pool = getPool();
  const id = uuid();
  const now = new Date().toISOString();
  const prayerCount = postType === "prayer_request" ? 0 : undefined;

  if (pool) {
    await pool.query(
      `INSERT INTO posts (
        id, author_id, author_name, author_avatar_url, content, post_type,
        image_url, visibility, prayer_count, scripture_ref, group_id, created_at, updated_at
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$12)`,
      [
        id,
        userId,
        authorName,
        authorAvatarUrl ?? null,
        content,
        postType,
        imageUrl ?? null,
        visibility,
        postType === "prayer_request" ? 0 : 0,
        scriptureRef ?? null,
        groupId ?? null,
        now,
      ],
    );
    await pushAuthEvent("post_created", { userId, metadata: { postId: id, postType } });
    const created = {
      id,
      authorId: userId,
      authorName,
      content,
      createdAt: now,
      likeCount: 0,
      postType,
      prayerCount,
      imageUrl,
      visibility,
      authorAvatarUrl,
      scriptureRef,
      commentCount: 0,
      groupId,
      groupName,
    };
    if (groupId) {
      await notifyGroupMembersNewPost(groupId, userId, authorName, id, groupName);
    } else {
      await notifyFollowersNewPost(userId, authorName, id, visibility);
    }
    return created;
  }

  const post: PostRecord = {
    id,
    authorId: userId,
    authorName,
    content,
    createdAt: now,
    likeCount: 0,
    postType,
    prayerCount,
    imageUrl,
    visibility,
    authorAvatarUrl,
    scriptureRef,
    commentCount: 0,
    groupId,
    groupName,
  };
  db.postsById.set(id, post);
  db.commentsByPostId.set(id, []);
  db.likesByPostId.set(id, new Set());
  db.reactionsByPostId.set(id, new Map());
  db.prayerJoinsByPostId.set(id, new Set());
  await pushAuthEvent("post_created", { userId, metadata: { postId: id, postType } });
  if (groupId) {
    await notifyGroupMembersNewPost(groupId, userId, authorName, id, groupName);
  } else {
    await notifyFollowersNewPost(userId, authorName, id, visibility);
  }
  return post;
}

async function notifyGroupMembersNewPost(
  groupId: string,
  authorId: string,
  authorName: string,
  postId: string,
  groupName?: string,
): Promise<void> {
  const name = groupName ?? (await getGroupName(groupId)) ?? "your group";
  const members = await listGroupMemberIds(groupId);
  const preview = `${authorName} shared in ${name}`;
  for (const memberId of members) {
    if (memberId === authorId) continue;
    await createNotification({
      userId: memberId,
      type: "group_post",
      actorId: authorId,
      actorName: authorName,
      targetId: postId,
      body: preview,
    });
  }
}

async function canViewPost(post: PostRecord, viewerId?: string): Promise<boolean> {
  if (post.groupId) {
    if (!viewerId) return false;
    return isGroupMember(post.groupId, viewerId);
  }
  if (post.visibility === "public") return true;
  if (!viewerId) return false;
  if (post.authorId === viewerId) return true;
  if (post.visibility === "private") return false;
  if (post.visibility === "friends") {
    return isFollowing(viewerId, post.authorId);
  }
  return false;
}

export async function listPosts(options: ListPostsOptions = {}): Promise<PostRecord[]> {
  const { limit = 50, offset = 0, type, search, viewerId, feed = "all", groupId, mode = "chronological" } =
    options;
  const pool = getPool();

  if (pool) {
    const conditions: string[] = [];
    const params: unknown[] = [];
    let viewerParamN: number | null = null;

    if (viewerId) {
      const viewerN = params.length + 1;
      viewerParamN = viewerN;
      params.push(viewerId);
      if (feed === "groups" || groupId) {
        if (groupId) {
          conditions.push(`p.group_id = $${params.length + 1}`);
          params.push(groupId);
          conditions.push(`EXISTS (
            SELECT 1 FROM group_members gm WHERE gm.group_id = p.group_id AND gm.user_id = $${viewerN}
          )`);
        } else {
          conditions.push(`p.group_id IS NOT NULL`);
          conditions.push(`p.group_id IN (SELECT group_id FROM group_members WHERE user_id = $${viewerN})`);
        }
      } else {
        conditions.push(`p.group_id IS NULL`);
        conditions.push(`(
          p.visibility = 'public'
          OR p.author_id = $${viewerN}
          OR (p.visibility = 'friends' AND EXISTS (
            SELECT 1 FROM follows f WHERE f.follower_id = $${viewerN} AND f.following_id = p.author_id
          ))
        )`);
        if (feed === "following") {
          conditions.push(`(
            p.author_id = $${viewerN}
            OR p.author_id IN (SELECT following_id FROM follows WHERE follower_id = $${viewerN})
          )`);
        }
      }
    } else {
      conditions.push(`p.group_id IS NULL`);
      conditions.push(`p.visibility = 'public'`);
    }
    if (type) {
      conditions.push(`p.post_type = $${params.length + 1}`);
      params.push(type);
    }
    if (search) {
      const term = `%${search.toLowerCase()}%`;
      const n = params.length + 1;
      conditions.push(`(LOWER(p.content) LIKE $${n} OR LOWER(p.author_name) LIKE $${n})`);
      params.push(term);
    }

    const where = conditions.length ? `WHERE ${conditions.join(" AND ")}` : "";
    params.push(limit, offset);
    const limitN = params.length - 1;
    const offsetN = params.length;
    const rankedOrder =
      mode === "ranked" && feed !== "following" && viewerParamN != null
        ? `ORDER BY (
            (EXTRACT(EPOCH FROM (NOW() - p.created_at)) / 3600.0) * -0.5
            + COALESCE(p.like_count, 0) * 2
            + COALESCE(p.prayer_count, 0) * 3
            + COALESCE(p.comment_count, 0)
            + CASE WHEN EXISTS (
              SELECT 1 FROM follows f WHERE f.follower_id = $${viewerParamN} AND f.following_id = p.author_id
            ) THEN 15 ELSE 0 END
          ) DESC`
        : `ORDER BY p.created_at DESC`;

    const res = await pool.query(
      `SELECT p.*, g.name AS group_name
       FROM posts p
       LEFT JOIN fellowship_groups g ON g.id = p.group_id
       ${where}
       ${rankedOrder} LIMIT $${limitN} OFFSET $${offsetN}`,
      params,
    );
    const posts = res.rows.map((r) => rowToPost(r));
    for (const p of posts) {
      const snap = await getReactionSnapshot(p.id, viewerId);
      syncLegacyLikeCount(p, snap.counts);
      if (p.postType === "prayer_request") p.prayerCount = snap.prayerJoinCount;
    }
    return posts;
  }

  let posts = [...db.postsById.values()];
  const visible: PostRecord[] = [];
  for (const p of posts) {
    if (await canViewPost(p, viewerId)) visible.push(p);
  }
  posts = visible;

  if (feed === "groups" || groupId) {
    if (groupId) {
      posts = posts.filter((p) => p.groupId === groupId);
    } else if (viewerId) {
      const memberIds = new Set(await listMemberGroupIds(viewerId));
      posts = posts.filter((p) => p.groupId && memberIds.has(p.groupId));
    } else {
      posts = [];
    }
  } else {
    posts = posts.filter((p) => !p.groupId);
    if (feed === "following" && viewerId) {
      const followingIds = new Set(await listFollowingIds(viewerId));
      followingIds.add(viewerId);
      posts = posts.filter((p) => followingIds.has(p.authorId));
    }
  }

  if (type) posts = posts.filter((p) => p.postType === type);
  if (search) {
    const q = search.toLowerCase();
    posts = posts.filter(
      (p) =>
        p.content.toLowerCase().includes(q) ||
        p.authorName.toLowerCase().includes(q),
    );
  }
  if (mode === "ranked" && feed !== "following" && viewerId) {
    const followingIds = new Set(await listFollowingIds(viewerId));
    const score = (p: PostRecord) => {
      const ageH = (Date.now() - new Date(p.createdAt).getTime()) / 3600000;
      return (
        ageH * -0.5 +
        (p.likeCount ?? 0) * 2 +
        (p.prayerCount ?? 0) * 3 +
        (p.commentCount ?? 0) +
        (followingIds.has(p.authorId) ? 15 : 0)
      );
    };
    posts.sort((a, b) => score(b) - score(a));
  } else {
    posts.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  }
  const slice = posts.slice(offset, offset + limit);
  for (const p of slice) {
    const snap = memoryReactionSnapshot(p.id, viewerId);
    syncLegacyLikeCount(p, snap.counts);
    if (p.postType === "prayer_request") p.prayerCount = snap.prayerJoinCount;
  }
  return slice;
}

export async function getPost(postId: string, viewerId?: string): Promise<PostRecord | null> {
  const pool = getPool();
  let post: PostRecord | null = null;

  if (pool) {
    const res = await pool.query(
      `SELECT p.*, g.name AS group_name
       FROM posts p
       LEFT JOIN fellowship_groups g ON g.id = p.group_id
       WHERE p.id = $1`,
      [postId],
    );
    if (res.rows.length === 0) return null;
    post = rowToPost(res.rows[0]);
  } else {
    post = db.postsById.get(postId) ?? null;
  }
  if (!post) return null;
  if (!(await canViewPost(post, viewerId))) return null;

  const snap = pool
    ? await getReactionSnapshot(postId, viewerId)
    : memoryReactionSnapshot(postId, viewerId);
  syncLegacyLikeCount(post, snap.counts);
  if (post.postType === "prayer_request") post.prayerCount = snap.prayerJoinCount;
  return post;
}

export async function getReactionSnapshot(
  postId: string,
  viewerId?: string,
): Promise<PostReactionSnapshot> {
  const pool = getPool();
  if (!pool) return memoryReactionSnapshot(postId, viewerId);

  const countRes = await pool.query(
    `SELECT reaction_type, COUNT(*)::int AS cnt
     FROM post_reactions WHERE post_id = $1 GROUP BY reaction_type`,
    [postId],
  );
  const counts = emptyReactionCounts();
  for (const row of countRes.rows) {
    const t = row.reaction_type as ReactionType;
    if (t in counts) counts[t as keyof ReactionCounts] = row.cnt;
  }

  let myReaction: ReactionType | null = null;
  if (viewerId) {
    const mine = await pool.query(
      `SELECT reaction_type FROM post_reactions WHERE post_id = $1 AND user_id = $2`,
      [postId, viewerId],
    );
    if (mine.rows.length > 0) myReaction = mine.rows[0].reaction_type as ReactionType;
  }

  const joinRes = await pool.query(
    `SELECT COUNT(*)::int AS cnt FROM post_prayer_joins WHERE post_id = $1`,
    [postId],
  );
  let joinedPrayerByMe = false;
  if (viewerId) {
    const mineJoin = await pool.query(
      `SELECT 1 FROM post_prayer_joins WHERE post_id = $1 AND user_id = $2`,
      [postId, viewerId],
    );
    joinedPrayerByMe = mineJoin.rows.length > 0;
  }
  return {
    counts,
    myReaction,
    prayerJoinCount: joinRes.rows[0]?.cnt ?? 0,
    joinedPrayerByMe,
  };
}

export async function reactToPost(
  postId: string,
  userId: string,
  reactionType: ReactionType,
  reactorName?: string,
): Promise<{ post: PostRecord; snapshot: PostReactionSnapshot }> {
  if (!VALID_REACTIONS.includes(reactionType)) {
    throw new Error("invalid_reaction");
  }

  const post = await getPost(postId, userId);
  if (!post) throw new Error("post_not_found");

  const pool = getPool();
  let notifyAuthor = false;

  if (pool) {
    const existing = await pool.query(
      `SELECT reaction_type FROM post_reactions WHERE post_id = $1 AND user_id = $2`,
      [postId, userId],
    );
    if (existing.rows.length > 0 && existing.rows[0].reaction_type === reactionType) {
      await pool.query(`DELETE FROM post_reactions WHERE post_id = $1 AND user_id = $2`, [
        postId,
        userId,
      ]);
      await clearActorPostReactionNotifications(post.authorId, postId, userId);
    } else if (existing.rows.length > 0) {
      await pool.query(
        `UPDATE post_reactions SET reaction_type = $3, created_at = NOW()
         WHERE post_id = $1 AND user_id = $2`,
        [postId, userId, reactionType],
      );
      // Notify only when switching to a new reaction type (not toggle-off)
      notifyAuthor = true;
    } else {
      await pool.query(
        `INSERT INTO post_reactions (post_id, user_id, reaction_type) VALUES ($1,$2,$3)`,
        [postId, userId, reactionType],
      );
      notifyAuthor = true;
    }
  } else {
    const reactions = db.reactionsByPostId.get(postId) ?? new Map<string, string>();
    const current = reactions.get(userId);
    if (current === reactionType) {
      reactions.delete(userId);
      const likes = db.likesByPostId.get(postId) ?? new Set();
      likes.delete(userId);
      db.likesByPostId.set(postId, likes);
      await clearActorPostReactionNotifications(post.authorId, postId, userId);
    } else {
      reactions.set(userId, reactionType);
      notifyAuthor = true;
      if (reactionType === "amen" || reactionType === "like") {
        const likes = db.likesByPostId.get(postId) ?? new Set();
        likes.add(userId);
        db.likesByPostId.set(postId, likes);
      }
    }
    db.reactionsByPostId.set(postId, reactions);
  }

  if (notifyAuthor && post.authorId !== userId && reactorName) {
    await clearActorPostReactionNotifications(post.authorId, postId, userId);
    const label =
      reactionType === "amen"
        ? "said Amen"
        : reactionType === "praying"
          ? "is praying"
          : reactionType === "love"
            ? "loved"
            : reactionType === "thankful"
              ? "is thankful"
              : reactionType === "careful"
                ? "is lifting you up"
                : reactionType === "like"
                  ? "liked"
                  : "reacted";
    await createNotification({
      userId: post.authorId,
      type: "post_reaction",
      actorId: userId,
      actorName: reactorName,
      targetId: postId,
      body: `${reactorName} ${label} on your post`,
    });
  }

  const updated = (await getPost(postId, userId))!;
  const snapshot = pool
    ? await getReactionSnapshot(postId, userId)
    : memoryReactionSnapshot(postId, userId);
  syncLegacyLikeCount(updated, snapshot.counts);
  return { post: updated, snapshot };
}

export async function joinPrayer(
  postId: string,
  userId: string,
  joinerName?: string,
): Promise<{ post: PostRecord; joined: boolean }> {
  const post = await getPost(postId, userId);
  if (!post) throw new Error("post_not_found");

  const pool = getPool();
  let joined = false;

  if (pool) {
    const existing = await pool.query(
      `SELECT 1 FROM post_prayer_joins WHERE post_id = $1 AND user_id = $2`,
      [postId, userId],
    );
    if (existing.rows.length > 0) {
      await pool.query(`DELETE FROM post_prayer_joins WHERE post_id = $1 AND user_id = $2`, [
        postId,
        userId,
      ]);
    } else {
      await pool.query(`INSERT INTO post_prayer_joins (post_id, user_id) VALUES ($1,$2)`, [
        postId,
        userId,
      ]);
      joined = true;
    }
    await pool.query(
      `UPDATE posts SET prayer_count = (
        SELECT COUNT(*) FROM post_prayer_joins WHERE post_id = $1
      ), updated_at = NOW() WHERE id = $1`,
      [postId],
    );
  } else {
    const joins = db.prayerJoinsByPostId.get(postId) ?? new Set();
    if (joins.has(userId)) {
      joins.delete(userId);
    } else {
      joins.add(userId);
      joined = true;
    }
    if (post.postType === "prayer_request") {
      post.prayerCount = joins.size;
      db.postsById.set(postId, post);
    }
    db.prayerJoinsByPostId.set(postId, joins);
  }

  if (joined && post.authorId !== userId && joinerName) {
    await createNotification({
      userId: post.authorId,
      type: "post_prayer",
      actorId: userId,
      actorName: joinerName,
      targetId: postId,
      body: `${joinerName} joined in prayer on your post`,
    });
  }

  const updated = (await getPost(postId, userId))!;
  return { post: updated, joined };
}

export async function addComment(
  postId: string,
  userId: string,
  authorName: string,
  content: string,
  parentId?: string,
): Promise<CommentRecord> {
  const post = await getPost(postId, userId);
  if (!post) throw new Error("post_not_found");

  if (parentId) {
    const { comments: existing } = await listComments(postId, { limit: 500 });
    const parent = existing.find((c) => c.id === parentId);
    if (!parent) throw new Error("parent_comment_not_found");
  }

  const id = uuid();
  const now = new Date().toISOString();
  const pool = getPool();

  if (pool) {
    await pool.query(
      `INSERT INTO post_comments (id, post_id, author_id, author_name, content, parent_id, created_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7)`,
      [id, postId, userId, authorName, content, parentId ?? null, now],
    );
    await pool.query(`UPDATE posts SET comment_count = comment_count + 1 WHERE id = $1`, [postId]);
  } else {
    const comment: CommentRecord = {
      id,
      postId,
      authorId: userId,
      authorName,
      content,
      createdAt: now,
      parentId,
    };
    const comments = db.commentsByPostId.get(postId) ?? [];
    comments.push(comment);
    db.commentsByPostId.set(postId, comments);
    const memPost = db.postsById.get(postId);
    if (memPost) {
      memPost.commentCount = (memPost.commentCount ?? 0) + 1;
      db.postsById.set(postId, memPost);
    }
  }

  if (post.authorId !== userId) {
    await createNotification({
      userId: post.authorId,
      type: "new_comment",
      actorId: userId,
      actorName: authorName,
      targetId: postId,
      body: content.length > 120 ? `${content.slice(0, 117)}…` : content,
    });
  }

  for (const username of parseMentions(content)) {
    const mentioned = await getUserByUsername(username);
    if (!mentioned || mentioned.id === userId || mentioned.id === post.authorId) continue;
    await createNotification({
      userId: mentioned.id,
      type: "mention",
      actorId: userId,
      actorName: authorName,
      targetId: postId,
      body: `${authorName} mentioned you: ${content.length > 80 ? `${content.slice(0, 77)}…` : content}`,
    });
  }

  await pushAuthEvent("comment_added", { userId, metadata: { postId, commentId: id, parentId } });
  return { id, postId, authorId: userId, authorName, content, createdAt: now, parentId };
}

export interface CommentListResult {
  comments: CommentRecord[];
  total: number;
  hasMore: boolean;
}

async function enrichCommentsWithLikes(
  comments: CommentRecord[],
  viewerId?: string,
): Promise<CommentRecord[]> {
  if (comments.length === 0) return comments;
  const ids = comments.map((c) => c.id);
  const pool = getPool();

  if (pool) {
    const counts = await pool.query(
      `SELECT comment_id, COUNT(*)::int AS cnt
       FROM comment_reactions WHERE comment_id = ANY($1::uuid[]) GROUP BY comment_id`,
      [ids],
    );
    const countMap = new Map<string, number>();
    for (const row of counts.rows) countMap.set(row.comment_id, row.cnt);

    let mine = new Set<string>();
    if (viewerId) {
      const liked = await pool.query(
        `SELECT comment_id FROM comment_reactions WHERE comment_id = ANY($1::uuid[]) AND user_id = $2`,
        [ids, viewerId],
      );
      mine = new Set(liked.rows.map((r) => r.comment_id as string));
    }

    return comments.map((c) => ({
      ...c,
      likeCount: countMap.get(c.id) ?? 0,
      likedByMe: viewerId ? mine.has(c.id) : false,
    }));
  }

  return comments.map((c) => {
    const likers = db.commentReactionsByCommentId.get(c.id) ?? new Set<string>();
    return {
      ...c,
      likeCount: likers.size,
      likedByMe: viewerId ? likers.has(viewerId) : false,
    };
  });
}

export async function listComments(
  postId: string,
  options: { offset?: number; limit?: number; viewerId?: string } = {},
): Promise<CommentListResult> {
  const offset = options.offset ?? 0;
  const limit = Math.min(options.limit ?? 50, 100);
  const pool = getPool();

  if (pool) {
    const totalRes = await pool.query(
      `SELECT COUNT(*)::int AS cnt FROM post_comments WHERE post_id = $1`,
      [postId],
    );
    const total = totalRes.rows[0]?.cnt ?? 0;
    const res = await pool.query(
      `SELECT id, post_id, author_id, author_name, content, parent_id, created_at
       FROM post_comments WHERE post_id = $1 ORDER BY created_at ASC
       LIMIT $2 OFFSET $3`,
      [postId, limit, offset],
    );
    const comments = res.rows.map((r) => ({
      id: r.id,
      postId: r.post_id,
      authorId: r.author_id,
      authorName: r.author_name,
      content: r.content,
      createdAt: new Date(r.created_at).toISOString(),
      parentId: r.parent_id ?? undefined,
    }));
    const enriched = await enrichCommentsWithLikes(comments, options.viewerId);
    return { comments: enriched, total, hasMore: offset + enriched.length < total };
  }

  const all = db.commentsByPostId.get(postId) ?? [];
  const slice = all.slice(offset, offset + limit);
  const enriched = await enrichCommentsWithLikes(slice, options.viewerId);
  return { comments: enriched, total: all.length, hasMore: offset + slice.length < all.length };
}

export async function likeComment(
  commentId: string,
  userId: string,
): Promise<{ likeCount: number; likedByMe: boolean }> {
  const pool = getPool();
  if (pool) {
    const existing = await pool.query(
      `SELECT 1 FROM comment_reactions WHERE comment_id = $1 AND user_id = $2`,
      [commentId, userId],
    );
    if (existing.rows.length > 0) {
      await pool.query(`DELETE FROM comment_reactions WHERE comment_id = $1 AND user_id = $2`, [
        commentId,
        userId,
      ]);
    } else {
      await pool.query(
        `INSERT INTO comment_reactions (comment_id, user_id, reaction_type) VALUES ($1,$2,'amen')`,
        [commentId, userId],
      );
    }
    const countRes = await pool.query(
      `SELECT COUNT(*)::int AS cnt FROM comment_reactions WHERE comment_id = $1`,
      [commentId],
    );
    const likedRes = await pool.query(
      `SELECT 1 FROM comment_reactions WHERE comment_id = $1 AND user_id = $2`,
      [commentId, userId],
    );
    return {
      likeCount: countRes.rows[0]?.cnt ?? 0,
      likedByMe: likedRes.rows.length > 0,
    };
  }

  const likers = db.commentReactionsByCommentId.get(commentId) ?? new Set<string>();
  if (likers.has(userId)) {
    likers.delete(userId);
  } else {
    likers.add(userId);
  }
  db.commentReactionsByCommentId.set(commentId, likers);
  return { likeCount: likers.size, likedByMe: likers.has(userId) };
}

export async function getUserPostsForViewer(
  authorId: string,
  viewerId?: string,
): Promise<PostRecord[]> {
  const all = await getUserPosts(authorId);
  const visible: PostRecord[] = [];
  for (const p of all) {
    if (await canViewPost(p, viewerId)) visible.push(p);
  }
  for (const p of visible) {
    const snap = getPool()
      ? await getReactionSnapshot(p.id, viewerId)
      : memoryReactionSnapshot(p.id, viewerId);
    syncLegacyLikeCount(p, snap.counts);
    if (p.postType === "prayer_request") p.prayerCount = snap.prayerJoinCount;
  }
  return visible;
}

export async function getUserPosts(userId: string): Promise<PostRecord[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT * FROM posts WHERE author_id = $1 ORDER BY created_at DESC LIMIT 100`,
      [userId],
    );
    const posts = res.rows.map((r) => rowToPost(r));
    for (const p of posts) {
      const snap = await getReactionSnapshot(p.id, userId);
      syncLegacyLikeCount(p, snap.counts);
      if (p.postType === "prayer_request") p.prayerCount = snap.prayerJoinCount;
    }
    return posts;
  }
  return [...db.postsById.values()]
    .filter((p) => p.authorId === userId)
    .sort((a, b) => b.createdAt.localeCompare(a.createdAt));
}

export async function reportPost(
  postId: string,
  userId: string,
  reason: string,
  details?: string,
): Promise<ReportResult> {
  const post = await getPost(postId, userId);
  if (!post) throw new Error("post_not_found");

  const caseId = uuid();
  const now = new Date().toISOString();
  const trimmedReason = (reason || "other").trim();
  const pool = getPool();

  if (pool) {
    await pool.query(
      `INSERT INTO moderation_cases (
        id, reporter_user_id, target_type, target_id, reason, details, status, created_at, updated_at
      ) VALUES ($1,$2,'post',$3,$4,$5,'open',$6,$6)`,
      [caseId, userId, postId, trimmedReason, details ?? null, now],
    );
  } else {
    const reports = db.reportsByPostId.get(postId) ?? [];
    reports.push({ id: caseId, userId, reason: trimmedReason, createdAt: now });
    db.reportsByPostId.set(postId, reports);
    db.moderationCases.push({
      id: caseId,
      reporterUserId: userId,
      targetType: "post",
      targetId: postId,
      reason: trimmedReason,
      details,
      status: "open",
      createdAt: now,
      updatedAt: now,
    });
  }

  await pushAuthEvent("post_reported", {
    userId,
    metadata: { postId, reason: trimmedReason, caseId },
  });

  return {
    success: true,
    caseId,
    message: "Report submitted. Our team will review it.",
  };
}

export async function listModerationCases(options: {
  status?: string;
  limit?: number;
  offset?: number;
} = {}): Promise<{ cases: ModerationCaseRecord[]; total: number }> {
  const limit = Math.min(options.limit ?? 50, 200);
  const offset = options.offset ?? 0;
  const pool = getPool();

  if (pool) {
    const params: unknown[] = [];
    let where = "";
    if (options.status) {
      where = "WHERE status = $1";
      params.push(options.status);
    }
    const countRes = await pool.query(
      `SELECT COUNT(*)::int AS cnt FROM moderation_cases ${where}`,
      params,
    );
    params.push(limit, offset);
    const res = await pool.query(
      `SELECT * FROM moderation_cases ${where}
       ORDER BY created_at DESC LIMIT $${params.length - 1} OFFSET $${params.length}`,
      params,
    );
    return {
      total: countRes.rows[0]?.cnt ?? 0,
      cases: res.rows.map((r) => ({
        id: r.id,
        reporterUserId: r.reporter_user_id,
        targetType: r.target_type,
        targetId: r.target_id,
        reason: r.reason,
        details: r.details ?? undefined,
        status: r.status,
        createdAt: new Date(r.created_at).toISOString(),
        updatedAt: new Date(r.updated_at).toISOString(),
      })),
    };
  }

  let cases = [...db.moderationCases];
  if (options.status) cases = cases.filter((c) => c.status === options.status);
  cases.sort((a, b) => b.createdAt.localeCompare(a.createdAt));
  return { total: cases.length, cases: cases.slice(offset, offset + limit) };
}
