import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db, pushAuthEvent as pushAuthEventMemory } from "../common/memory-store";
import { Preferences, NotificationPreferences, UserRecord, UserGender } from "../common/types";
import { SessionRecord } from "../common/memory-store";
import { validateAndNormalizePhoneE164, maskPhoneE164 } from "../common/phone";
import { config } from "../config";

export async function pushAuthEvent(
  eventType: string,
  payload: { userId?: string; email?: string; phone?: string; metadata?: Record<string, unknown> } = {},
): Promise<void> {
  const pool = getPool();
  const phoneE164 = payload.phone ? validateAndNormalizePhoneE164(payload.phone) : null;
  if (pool) {
    await pool.query(
      `INSERT INTO auth_events (id, user_id, phone_e164, event_type, metadata)
       VALUES ($1, $2, $3, $4, $5)`,
      [uuid(), payload.userId ?? null, phoneE164, eventType, JSON.stringify(payload.metadata ?? {})],
    );
    return;
  }
  pushAuthEventMemory(eventType, payload);
}

export async function getUserByPhone(phone: string): Promise<UserRecord | null> {
  const phoneE164 = validateAndNormalizePhoneE164(phone);
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, phone_e164, username, display_name, profile_picture_url, bio, gender, onboarding_completed_at,
              age_attested_at, community_guidelines_accepted_at, created_at,
              two_fa_enabled, deleted_at
       FROM users
       WHERE phone_e164 = $1 AND is_active = TRUE AND deleted_at IS NULL`,
      [phoneE164],
    );
    if (res.rows.length === 0) return null;
    return rowToUser(res.rows[0]);
  }
  const user = db.usersByPhone.get(phoneE164) ?? db.usersByPhone.get(phone) ?? null;
  if (user?.deletedAt) return null;
  return user;
}

export async function getUserById(userId: string): Promise<UserRecord | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, phone_e164, username, display_name, profile_picture_url, bio, gender, onboarding_completed_at,
              age_attested_at, community_guidelines_accepted_at, created_at,
              two_fa_enabled, deleted_at
       FROM users WHERE id = $1 AND deleted_at IS NULL`,
      [userId],
    );
    if (res.rows.length === 0) return null;
    return rowToUser(res.rows[0]);
  }
  for (const u of db.usersByPhone.values()) {
    if (u.id === userId && !u.deletedAt) return u;
  }
  return null;
}

function rowToUser(r: Record<string, unknown>): UserRecord {
  return {
    id: r.id as string,
    phone: r.phone_e164 as string,
    username: (r.username as string) ?? undefined,
    avatarUrl: (r.profile_picture_url as string) ?? undefined,
    bio: (r.bio as string) ?? undefined,
    gender: (r.gender as UserRecord["gender"]) ?? undefined,
    onboardingCompletedAt: r.onboarding_completed_at
      ? new Date(r.onboarding_completed_at as string).toISOString()
      : undefined,
    ageAttestedAt: r.age_attested_at
      ? new Date(r.age_attested_at as string).toISOString()
      : undefined,
    communityGuidelinesAcceptedAt: r.community_guidelines_accepted_at
      ? new Date(r.community_guidelines_accepted_at as string).toISOString()
      : undefined,
    twoFaEnabled: r.two_fa_enabled === true,
    deletedAt: r.deleted_at ? new Date(r.deleted_at as string).toISOString() : undefined,
    createdAt: new Date(r.created_at as string).toISOString(),
  };
}

export async function createUser(user: UserRecord): Promise<void> {
  const phoneE164 = validateAndNormalizePhoneE164(user.phone!);
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO users (
        id, phone_e164, username, profile_picture_url, bio, phone_verified,
        age_attested_at, community_guidelines_accepted_at, created_at, updated_at
      ) VALUES ($1,$2,$3,$4,$5,TRUE,$6,$7,$8,$8)`,
      [
        user.id,
        phoneE164,
        user.username ?? null,
        user.avatarUrl ?? null,
        user.bio ?? null,
        user.ageAttestedAt ?? null,
        user.communityGuidelinesAcceptedAt ?? null,
        user.createdAt,
      ],
    );
    return;
  }
  db.usersByPhone.set(phoneE164, { ...user, phone: phoneE164 });
}

export async function markOnboardingCompleted(userId: string): Promise<void> {
  const now = new Date().toISOString();
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE users SET onboarding_completed_at = $2, updated_at = NOW() WHERE id = $1`,
      [userId, now],
    );
    return;
  }
  const user = await getUserById(userId);
  if (user) {
    user.onboardingCompletedAt = now;
    if (user.phone) db.usersByPhone.set(validateAndNormalizePhoneE164(user.phone), user);
  }
}

export async function getUserByUsername(username: string): Promise<UserRecord | null> {
  const trimmed = username.trim();
  if (!trimmed) return null;
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, phone_e164, username, display_name, profile_picture_url, bio, gender, onboarding_completed_at,
              age_attested_at, community_guidelines_accepted_at, created_at,
              two_fa_enabled, deleted_at
       FROM users
       WHERE LOWER(username) = LOWER($1) AND deleted_at IS NULL
       LIMIT 1`,
      [trimmed],
    );
    if (res.rows.length === 0) return null;
    return rowToUser(res.rows[0]);
  }
  for (const u of db.usersByPhone.values()) {
    if (u.username?.toLowerCase() === trimmed.toLowerCase() && !u.deletedAt) return u;
  }
  return null;
}

export async function updateUserFields(
  userId: string,
  fields: Partial<Pick<UserRecord, "username" | "avatarUrl" | "bio" | "gender">>,
): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE users SET
        username = COALESCE($2, username),
        profile_picture_url = COALESCE($3, profile_picture_url),
        bio = COALESCE($4, bio),
        gender = COALESCE($5, gender),
        updated_at = NOW()
       WHERE id = $1`,
      [
        userId,
        fields.username !== undefined ? fields.username ?? null : null,
        fields.avatarUrl !== undefined ? fields.avatarUrl ?? null : null,
        fields.bio !== undefined ? fields.bio ?? null : null,
        fields.gender !== undefined ? fields.gender ?? null : null,
      ],
    );
    return;
  }
  const user = await getUserById(userId);
  if (user) {
    if (fields.username !== undefined) user.username = fields.username;
    if (fields.avatarUrl !== undefined) user.avatarUrl = fields.avatarUrl;
    if (fields.bio !== undefined) user.bio = fields.bio;
    if (fields.gender !== undefined) user.gender = fields.gender;
    if (user.phone) db.usersByPhone.set(validateAndNormalizePhoneE164(user.phone), user);
  }
}

export async function getTotpSecret(userId: string): Promise<string | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(`SELECT totp_secret FROM users WHERE id = $1`, [userId]);
    return (res.rows[0]?.totp_secret as string) ?? null;
  }
  const user = await getUserById(userId);
  return user?.totpSecret ?? null;
}

export async function isTwoFaEnabled(userId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(`SELECT two_fa_enabled FROM users WHERE id = $1`, [userId]);
    return res.rows[0]?.two_fa_enabled === true;
  }
  const user = await getUserById(userId);
  return user?.twoFaEnabled === true;
}

export async function setTotpSecret(userId: string, secret: string, enabled: boolean): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE users SET totp_secret = $2, two_fa_enabled = $3, updated_at = NOW() WHERE id = $1`,
      [userId, secret, enabled],
    );
    return;
  }
  const user = await getUserById(userId);
  if (user && user.phone) {
    user.totpSecret = secret;
    user.twoFaEnabled = enabled;
    db.usersByPhone.set(validateAndNormalizePhoneE164(user.phone), user);
  }
}

export async function clearTwoFa(userId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE users SET totp_secret = NULL, two_fa_enabled = FALSE, updated_at = NOW() WHERE id = $1`,
      [userId],
    );
    return;
  }
  const user = await getUserById(userId);
  if (user && user.phone) {
    user.totpSecret = undefined;
    user.twoFaEnabled = false;
    db.usersByPhone.set(validateAndNormalizePhoneE164(user.phone), user);
  }
}

export async function softDeleteUser(userId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `UPDATE users SET is_active = FALSE, deleted_at = NOW(), updated_at = NOW()
       WHERE id = $1 AND deleted_at IS NULL`,
      [userId],
    );
    if ((res.rowCount ?? 0) === 0) return false;
    await revokeAllSessionsForUser(userId);
    return true;
  }
  let found = false;
  for (const [key, user] of db.usersByPhone.entries()) {
    if (user.id === userId) {
      user.deletedAt = new Date().toISOString();
      db.usersByPhone.set(key, user);
      found = true;
      break;
    }
  }
  if (found) await revokeAllSessionsForUser(userId);
  return found;
}

export async function exportUserData(userId: string): Promise<Record<string, unknown> | null> {
  const user = await getUserById(userId);
  if (!user) return null;

  const prefs = await getPreferences(userId);
  const sessions = await listActiveSessions(userId);
  const pool = getPool();
  let authEvents: Array<Record<string, unknown>> = [];

  if (pool) {
    const res = await pool.query(
      `SELECT event_type, metadata, created_at FROM auth_events
       WHERE user_id = $1 ORDER BY created_at DESC LIMIT 100`,
      [userId],
    );
    authEvents = res.rows.map((r) => ({
      eventType: r.event_type,
      metadata: r.metadata,
      createdAt: new Date(r.created_at).toISOString(),
    }));
  } else {
    authEvents = db.authEvents
      .filter((e) => e.userId === userId)
      .slice(-100)
      .map((e) => ({
        eventType: e.eventType,
        metadata: e.metadata,
        createdAt: e.createdAt,
      }));
  }

  return {
    exportedAt: new Date().toISOString(),
    user: {
      id: user.id,
      phone: user.phone ? maskPhoneE164(user.phone) : null,
      username: user.username,
      bio: user.bio,
      avatarUrl: user.avatarUrl,
      ageAttestedAt: user.ageAttestedAt,
      communityGuidelinesAcceptedAt: user.communityGuidelinesAcceptedAt,
      twoFaEnabled: user.twoFaEnabled ?? false,
      createdAt: user.createdAt,
    },
    preferences: prefs,
    activeDevices: sessions.map((s) => ({
      deviceName: s.deviceName,
      expiresAt: new Date(s.expiresAt).toISOString(),
    })),
    recentAuthEvents: authEvents,
  };
}

export async function getPreferences(userId: string): Promise<Preferences> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT language, denomination, interests, updated_at FROM profiles WHERE user_id = $1`,
      [userId],
    );
    if (res.rows.length === 0) {
      return defaultPrefs();
    }
    const r = res.rows[0];
    return {
      language: r.language,
      denomination: r.denomination,
      interests: r.interests,
      updatedAt: new Date(r.updated_at).toISOString(),
    };
  }
  return db.preferencesByUserId.get(userId) ?? defaultPrefs();
}

export async function setPreferences(userId: string, prefs: Preferences): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO profiles (user_id, language, denomination, interests, updated_at)
       VALUES ($1,$2,$3,$4,NOW())
       ON CONFLICT (user_id) DO UPDATE SET
         language = EXCLUDED.language,
         denomination = EXCLUDED.denomination,
         interests = EXCLUDED.interests,
         updated_at = NOW()`,
      [userId, prefs.language, prefs.denomination, JSON.stringify(prefs.interests)],
    );
    return;
  }
  db.preferencesByUserId.set(userId, prefs);
}

function defaultPrefs(): Preferences {
  return {
    language: "en",
    denomination: "non_denom",
    interests: [],
    updatedAt: new Date().toISOString(),
  };
}

function defaultNotificationPrefs(): NotificationPreferences {
  return {
    pushEnabled: true,
    pushComments: true,
    pushReactions: true,
    pushSocial: true,
    pushGroups: true,
    pushPosts: true,
  };
}

export async function getNotificationPreferences(userId: string): Promise<NotificationPreferences> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT push_enabled, push_comments, push_reactions, push_social, push_groups, push_posts
       FROM profiles WHERE user_id = $1`,
      [userId],
    );
    if (res.rows.length === 0) return defaultNotificationPrefs();
    const r = res.rows[0];
    return {
      pushEnabled: r.push_enabled ?? true,
      pushComments: r.push_comments ?? true,
      pushReactions: r.push_reactions ?? true,
      pushSocial: r.push_social ?? true,
      pushGroups: r.push_groups ?? true,
      pushPosts: r.push_posts ?? true,
    };
  }
  return db.notificationPrefsByUserId.get(userId) ?? defaultNotificationPrefs();
}

export async function setNotificationPreferences(
  userId: string,
  prefs: Partial<NotificationPreferences>,
): Promise<NotificationPreferences> {
  const current = await getNotificationPreferences(userId);
  const updated: NotificationPreferences = {
    pushEnabled: prefs.pushEnabled ?? current.pushEnabled,
    pushComments: prefs.pushComments ?? current.pushComments,
    pushReactions: prefs.pushReactions ?? current.pushReactions,
    pushSocial: prefs.pushSocial ?? current.pushSocial,
    pushGroups: prefs.pushGroups ?? current.pushGroups,
    pushPosts: prefs.pushPosts ?? current.pushPosts,
  };

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO profiles (user_id, language, denomination, interests, updated_at,
        push_enabled, push_comments, push_reactions, push_social, push_groups, push_posts)
       VALUES ($1,'en','non_denom','[]',NOW(),$2,$3,$4,$5,$6,$7)
       ON CONFLICT (user_id) DO UPDATE SET
         push_enabled = EXCLUDED.push_enabled,
         push_comments = EXCLUDED.push_comments,
         push_reactions = EXCLUDED.push_reactions,
         push_social = EXCLUDED.push_social,
         push_groups = EXCLUDED.push_groups,
         push_posts = EXCLUDED.push_posts,
         updated_at = NOW()`,
      [
        userId,
        updated.pushEnabled,
        updated.pushComments,
        updated.pushReactions,
        updated.pushSocial,
        updated.pushGroups,
        updated.pushPosts,
      ],
    );
    return updated;
  }

  db.notificationPrefsByUserId.set(userId, updated);
  return updated;
}

export async function countActiveSessions(userId: string): Promise<number> {
  const pool = getPool();
  const now = Date.now();
  if (pool) {
    const res = await pool.query(
      `SELECT COUNT(*)::int AS cnt FROM sessions
       WHERE user_id = $1 AND is_revoked = FALSE AND expires_at > NOW()`,
      [userId],
    );
    return res.rows[0]?.cnt ?? 0;
  }
  let count = 0;
  for (const session of db.sessionsById.values()) {
    if (session.userId === userId && !session.isRevoked && session.expiresAt > now) {
      count += 1;
    }
  }
  return count;
}

export async function listActiveSessions(userId: string): Promise<SessionRecord[]> {
  const pool = getPool();
  const now = Date.now();
  if (pool) {
    const res = await pool.query(
      `SELECT id, user_id, refresh_token_hash, token_family_id, is_revoked, device_name,
              EXTRACT(EPOCH FROM expires_at)*1000 AS expires_at, created_at
       FROM sessions
       WHERE user_id = $1 AND is_revoked = FALSE AND expires_at > NOW()
       ORDER BY created_at ASC`,
      [userId],
    );
    return res.rows.map((r) => ({
      id: r.id,
      userId: r.user_id,
      refreshTokenHash: r.refresh_token_hash,
      tokenFamilyId: r.token_family_id,
      isRevoked: r.is_revoked,
      deviceName: r.device_name,
      expiresAt: Number(r.expires_at),
    }));
  }
  return [...db.sessionsById.values()].filter(
    (s) => s.userId === userId && !s.isRevoked && s.expiresAt > now,
  );
}

/** GAP-11: Revoke oldest active sessions until under device cap */
export async function enforceDeviceLimit(userId: string): Promise<void> {
  const max = config.maxDevicesPerUser;
  let active = await countActiveSessions(userId);
  while (active >= max) {
    const sessions = await listActiveSessions(userId);
    if (sessions.length === 0) break;
    const oldest = sessions[0];
    oldest.isRevoked = true;
    await updateSession(oldest);
    await pushAuthEvent("session_revoked_device_limit", {
      userId,
      metadata: { deviceName: oldest.deviceName },
    });
    active -= 1;
  }
}

export async function saveSession(session: SessionRecord): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO sessions (id, user_id, refresh_token_hash, token_family_id, is_revoked, device_name, expires_at)
       VALUES ($1,$2,$3,$4,$5,$6,to_timestamp($7/1000.0))`,
      [
        session.id,
        session.userId,
        session.refreshTokenHash,
        session.tokenFamilyId,
        session.isRevoked,
        session.deviceName,
        session.expiresAt,
      ],
    );
    return;
  }
  db.sessionsById.set(session.id, session);
}

export async function getSession(sessionId: string): Promise<SessionRecord | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, user_id, refresh_token_hash, token_family_id, is_revoked, device_name,
              EXTRACT(EPOCH FROM expires_at)*1000 AS expires_at
       FROM sessions WHERE id = $1`,
      [sessionId],
    );
    if (res.rows.length === 0) return null;
    const r = res.rows[0];
    return {
      id: r.id,
      userId: r.user_id,
      refreshTokenHash: r.refresh_token_hash,
      tokenFamilyId: r.token_family_id,
      isRevoked: r.is_revoked,
      deviceName: r.device_name,
      expiresAt: Number(r.expires_at),
    };
  }
  return db.sessionsById.get(sessionId) ?? null;
}

export async function updateSession(session: SessionRecord): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE sessions SET is_revoked = $2, revoked_at = CASE WHEN $2 THEN NOW() ELSE NULL END
       WHERE id = $1`,
      [session.id, session.isRevoked],
    );
    return;
  }
  db.sessionsById.set(session.id, session);
}

export async function revokeSessionsByFamily(tokenFamilyId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE sessions SET is_revoked = TRUE, revoked_at = NOW() WHERE token_family_id = $1`,
      [tokenFamilyId],
    );
    return;
  }
  for (const session of db.sessionsById.values()) {
    if (session.tokenFamilyId === tokenFamilyId) {
      session.isRevoked = true;
      db.sessionsById.set(session.id, session);
    }
  }
}

export async function revokeAllSessionsForUser(userId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE sessions SET is_revoked = TRUE, revoked_at = NOW() WHERE user_id = $1`,
      [userId],
    );
    return;
  }
  for (const session of db.sessionsById.values()) {
    if (session.userId === userId) {
      session.isRevoked = true;
      db.sessionsById.set(session.id, session);
    }
  }
}

export interface AuthEventRecord {
  id?: string;
  eventType: string;
  userId?: string;
  phone?: string;
  metadata?: Record<string, unknown>;
  createdAt: string;
}

export async function listAuthEvents(options: {
  userId?: string;
  eventType?: string;
  limit?: number;
  offset?: number;
}): Promise<{ events: AuthEventRecord[]; total: number }> {
  const limit = options.limit ?? 50;
  const offset = options.offset ?? 0;
  const pool = getPool();

  if (pool) {
    const conditions: string[] = [];
    const params: unknown[] = [];
    let idx = 1;

    if (options.userId) {
      conditions.push(`user_id = $${idx++}`);
      params.push(options.userId);
    }
    if (options.eventType) {
      conditions.push(`event_type = $${idx++}`);
      params.push(options.eventType);
    }

    const where = conditions.length ? `WHERE ${conditions.join(" AND ")}` : "";
    const countRes = await pool.query(`SELECT COUNT(*)::int AS cnt FROM auth_events ${where}`, params);
    const total = countRes.rows[0]?.cnt ?? 0;

    params.push(limit, offset);
    const res = await pool.query(
      `SELECT id, user_id, phone_e164, event_type, metadata, created_at
       FROM auth_events ${where}
       ORDER BY created_at DESC
       LIMIT $${idx++} OFFSET $${idx}`,
      params,
    );

    return {
      total,
      events: res.rows.map((r) => ({
        id: r.id as string,
        eventType: r.event_type as string,
        userId: r.user_id as string | undefined,
        phone: r.phone_e164 as string | undefined,
        metadata: r.metadata as Record<string, unknown>,
        createdAt: new Date(r.created_at).toISOString(),
      })),
    };
  }

  let events = db.authEvents.map((e, i) => ({
    id: String(i),
    eventType: e.eventType,
    userId: e.userId,
    phone: e.phone,
    metadata: e.metadata,
    createdAt: e.createdAt,
  }));

  if (options.userId) events = events.filter((e) => e.userId === options.userId);
  if (options.eventType) events = events.filter((e) => e.eventType === options.eventType);
  events.sort((a, b) => b.createdAt.localeCompare(a.createdAt));

  const total = events.length;
  return { total, events: events.slice(offset, offset + limit) };
}

export async function blockUser(
  blockerUserId: string,
  blockedUserId: string,
  reason?: string,
): Promise<void> {
  const target = await getUserById(blockedUserId);
  if (!target) throw new Error("user_not_found");

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO user_blocks (blocker_user_id, blocked_user_id, reason)
       VALUES ($1, $2, $3)
       ON CONFLICT (blocker_user_id, blocked_user_id) DO UPDATE SET reason = EXCLUDED.reason`,
      [blockerUserId, blockedUserId, reason ?? null],
    );
    return;
  }

  const list = db.blocksByBlocker.get(blockerUserId) ?? [];
  const existing = list.find((b) => b.blockedUserId === blockedUserId);
  if (existing) {
    existing.reason = reason;
  } else {
    list.push({
      blockedUserId,
      reason,
      createdAt: new Date().toISOString(),
    });
  }
  db.blocksByBlocker.set(blockerUserId, list);
}

export async function unblockUser(blockerUserId: string, blockedUserId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `DELETE FROM user_blocks WHERE blocker_user_id = $1 AND blocked_user_id = $2`,
      [blockerUserId, blockedUserId],
    );
    return (res.rowCount ?? 0) > 0;
  }

  const list = db.blocksByBlocker.get(blockerUserId) ?? [];
  const next = list.filter((b) => b.blockedUserId !== blockedUserId);
  if (next.length === list.length) return false;
  db.blocksByBlocker.set(blockerUserId, next);
  return true;
}

export async function listBlockedUsers(
  blockerUserId: string,
): Promise<Array<{ blockedUserId: string; username?: string; reason?: string; createdAt: string }>> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT b.blocked_user_id, b.reason, b.created_at, u.username
       FROM user_blocks b
       LEFT JOIN users u ON u.id = b.blocked_user_id
       WHERE b.blocker_user_id = $1
       ORDER BY b.created_at DESC`,
      [blockerUserId],
    );
    return res.rows.map((r) => ({
      blockedUserId: r.blocked_user_id as string,
      username: (r.username as string) ?? undefined,
      reason: (r.reason as string) ?? undefined,
      createdAt: new Date(r.created_at).toISOString(),
    }));
  }

  const list = db.blocksByBlocker.get(blockerUserId) ?? [];
  const result: Array<{ blockedUserId: string; username?: string; reason?: string; createdAt: string }> = [];
  for (const b of list) {
    const user = await getUserById(b.blockedUserId);
    result.push({
      blockedUserId: b.blockedUserId,
      username: user?.username,
      reason: b.reason,
      createdAt: b.createdAt,
    });
  }
  return result;
}

export async function listDirectoryUsers(
  viewerId: string,
  limit = 30,
): Promise<Array<{ id: string; username?: string; phone?: string; avatarUrl?: string; gender?: UserGender }>> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, username, phone_e164, profile_picture_url, gender
       FROM users
       WHERE id != $1 AND is_active = TRUE AND deleted_at IS NULL
       ORDER BY created_at DESC
       LIMIT $2`,
      [viewerId, limit],
    );
    return res.rows.map((r) => ({
      id: r.id as string,
      username: (r.username as string) ?? undefined,
      phone: (r.phone_e164 as string) ?? undefined,
      avatarUrl: (r.profile_picture_url as string) ?? undefined,
      gender: (r.gender as UserGender) ?? undefined,
    }));
  }
  const out: Array<{ id: string; username?: string; phone?: string; avatarUrl?: string; gender?: UserGender }> = [];
  for (const u of db.usersByPhone.values()) {
    if (u.id === viewerId || u.deletedAt) continue;
    out.push({
      id: u.id,
      username: u.username,
      phone: u.phone,
      avatarUrl: u.avatarUrl,
      gender: u.gender,
    });
    if (out.length >= limit) break;
  }
  return out;
}

export async function isUserBlocked(blockerUserId: string, blockedUserId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT 1 FROM user_blocks WHERE blocker_user_id = $1 AND blocked_user_id = $2 LIMIT 1`,
      [blockerUserId, blockedUserId],
    );
    return res.rows.length > 0;
  }
  return (db.blocksByBlocker.get(blockerUserId) ?? []).some((b) => b.blockedUserId === blockedUserId);
}
