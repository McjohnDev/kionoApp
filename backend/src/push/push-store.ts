import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";

export type PushPlatform = "android" | "ios" | "web";

export async function upsertPushToken(
  userId: string,
  platform: PushPlatform,
  token: string,
): Promise<void> {
  const trimmed = token.trim();
  if (!trimmed) throw new Error("push_token_empty");

  const pool = getPool();
  const now = new Date().toISOString();
  if (pool) {
    await pool.query(
      `INSERT INTO device_push_tokens (id, user_id, platform, token, created_at, updated_at)
       VALUES ($1, $2, $3, $4, $5, $5)
       ON CONFLICT (user_id, platform, token)
       DO UPDATE SET updated_at = EXCLUDED.updated_at`,
      [uuid(), userId, platform, trimmed, now],
    );
    return;
  }
  const key = `${userId}:${platform}`;
  db.pushTokensByKey.set(key, { userId, platform, token: trimmed, updatedAt: now });
}

export async function removePushTokens(tokens: string[]): Promise<void> {
  if (tokens.length === 0) return;
  const pool = getPool();
  if (pool) {
    await pool.query(`DELETE FROM device_push_tokens WHERE token = ANY($1::text[])`, [tokens]);
    return;
  }
  for (const [key, entry] of db.pushTokensByKey.entries()) {
    if (tokens.includes(entry.token)) {
      db.pushTokensByKey.delete(key);
    }
  }
}

export async function listPushTokensForUser(userId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT token FROM device_push_tokens WHERE user_id = $1 ORDER BY updated_at DESC`,
      [userId],
    );
    return res.rows.map((r) => r.token as string);
  }
  const out: string[] = [];
  for (const entry of db.pushTokensByKey.values()) {
    if (entry.userId === userId) out.push(entry.token);
  }
  return out;
}
