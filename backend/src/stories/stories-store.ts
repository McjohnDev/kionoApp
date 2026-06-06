import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";

export interface StoryRecord {
  id: string;
  authorId: string;
  authorName: string;
  authorAvatarUrl?: string;
  mediaUrl: string;
  mediaType: "image" | "video";
  createdAt: string;
  expiresAt: string;
}

export interface StoryAuthorGroup {
  authorId: string;
  authorName: string;
  authorAvatarUrl?: string;
  hasUnseen: boolean;
  stories: StoryRecord[];
}

type MemoryStory = StoryRecord & { viewedBy: Set<string> };

export async function createStory(input: {
  authorId: string;
  authorName: string;
  authorAvatarUrl?: string;
  mediaUrl: string;
  mediaType: "image" | "video";
}): Promise<StoryRecord> {
  const id = uuid();
  const now = new Date();
  const expiresAt = new Date(now.getTime() + 24 * 60 * 60 * 1000);
  const record: StoryRecord = {
    id,
    authorId: input.authorId,
    authorName: input.authorName,
    authorAvatarUrl: input.authorAvatarUrl,
    mediaUrl: input.mediaUrl,
    mediaType: input.mediaType,
    createdAt: now.toISOString(),
    expiresAt: expiresAt.toISOString(),
  };

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO stories (id, author_id, author_name, author_avatar_url, media_url, media_type, created_at, expires_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
      [
        id,
        input.authorId,
        input.authorName,
        input.authorAvatarUrl ?? null,
        input.mediaUrl,
        input.mediaType,
        record.createdAt,
        record.expiresAt,
      ],
    );
    await purgeExpiredStories();
  } else {
    db.storiesById.set(id, { ...record, viewedBy: new Set() });
  }
  return record;
}

async function purgeExpiredStories(): Promise<void> {
  const pool = getPool();
  if (!pool) return;
  await pool.query(`DELETE FROM stories WHERE expires_at <= NOW()`);
}

export async function listActiveStories(viewerId: string): Promise<StoryAuthorGroup[]> {
  const pool = getPool();
  const now = new Date().toISOString();

  if (pool) {
    await purgeExpiredStories();
    const res = await pool.query(
      `SELECT s.id, s.author_id, s.author_name, s.author_avatar_url, s.media_url, s.media_type,
              s.created_at, s.expires_at,
              EXISTS (
                SELECT 1 FROM story_views v
                WHERE v.story_id = s.id AND v.viewer_id = $1
              ) AS viewed_by_me
       FROM stories s
       WHERE s.expires_at > NOW()
       ORDER BY s.author_id, s.created_at ASC`,
      [viewerId],
    );

    const byAuthor = new Map<string, StoryAuthorGroup>();
    for (const r of res.rows) {
      const authorId = r.author_id as string;
      const story: StoryRecord = {
        id: r.id,
        authorId,
        authorName: r.author_name,
        authorAvatarUrl: r.author_avatar_url ?? undefined,
        mediaUrl: r.media_url,
        mediaType: r.media_type as "image" | "video",
        createdAt: new Date(r.created_at).toISOString(),
        expiresAt: new Date(r.expires_at).toISOString(),
      };
      const viewed = r.viewed_by_me as boolean;
      const group = byAuthor.get(authorId) ?? {
        authorId,
        authorName: story.authorName,
        authorAvatarUrl: story.authorAvatarUrl,
        hasUnseen: false,
        stories: [],
      };
      if (!viewed) group.hasUnseen = true;
      group.stories.push(story);
      byAuthor.set(authorId, group);
    }
    return [...byAuthor.values()].sort((a, b) => {
      const aLast = a.stories[a.stories.length - 1];
      const bLast = b.stories[b.stories.length - 1];
      return new Date(bLast.createdAt).getTime() - new Date(aLast.createdAt).getTime();
    });
  }

  const active = [...db.storiesById.values()].filter((s) => s.expiresAt > now);
  const byAuthor = new Map<string, StoryAuthorGroup>();
  for (const s of active) {
    const viewed = s.viewedBy.has(viewerId);
    const group = byAuthor.get(s.authorId) ?? {
      authorId: s.authorId,
      authorName: s.authorName,
      authorAvatarUrl: s.authorAvatarUrl,
      hasUnseen: false,
      stories: [],
    };
    if (!viewed) group.hasUnseen = true;
    group.stories.push(s);
    byAuthor.set(s.authorId, group);
  }
  return [...byAuthor.values()];
}

export async function markStoryViewed(storyId: string, viewerId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO story_views (story_id, viewer_id) VALUES ($1,$2) ON CONFLICT DO NOTHING`,
      [storyId, viewerId],
    );
    return;
  }
  const story = db.storiesById.get(storyId);
  if (story) story.viewedBy.add(viewerId);
}
