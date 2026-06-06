import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";
import { createNotification } from "../social/social-store";
import * as userStore from "../auth/user-store";
import { siblingLabel } from "../common/fellowship-labels";

export interface GroupRecord {
  id: string;
  name: string;
  description?: string;
  creatorId: string;
  visibility: "public" | "private";
  inviteCode?: string;
  createdAt: string;
  updatedAt: string;
  memberCount?: number;
  isMember?: boolean;
  myRole?: "owner" | "member";
}

function generateInviteCode(): string {
  const chars = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";
  let code = "";
  for (let i = 0; i < 8; i++) {
    code += chars[Math.floor(Math.random() * chars.length)];
  }
  return code;
}

export async function isGroupMember(groupId: string, userId: string): Promise<boolean> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT 1 FROM group_members WHERE group_id = $1 AND user_id = $2`,
      [groupId, userId],
    );
    return res.rows.length > 0;
  }
  return db.groupMembersByGroupId.get(groupId)?.has(userId) ?? false;
}

export async function listMemberGroupIds(userId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT group_id FROM group_members WHERE user_id = $1`,
      [userId],
    );
    return res.rows.map((r) => r.group_id as string);
  }
  const out: string[] = [];
  for (const [gid, members] of db.groupMembersByGroupId.entries()) {
    if (members.has(userId)) out.push(gid);
  }
  return out;
}

async function enrichGroup(row: GroupRecord, viewerId?: string): Promise<GroupRecord> {
  const pool = getPool();
  let memberCount = 0;
  let isMember = false;
  let myRole: GroupRecord["myRole"];

  if (pool) {
    const cnt = await pool.query(
      `SELECT COUNT(*)::int AS cnt FROM group_members WHERE group_id = $1`,
      [row.id],
    );
    memberCount = cnt.rows[0]?.cnt ?? 0;
    if (viewerId) {
      const mine = await pool.query(
        `SELECT role FROM group_members WHERE group_id = $1 AND user_id = $2`,
        [row.id, viewerId],
      );
      if (mine.rows.length > 0) {
        isMember = true;
        myRole = mine.rows[0].role as GroupRecord["myRole"];
      }
    }
  } else {
    const members = db.groupMembersByGroupId.get(row.id) ?? new Set();
    memberCount = members.size;
    if (viewerId && members.has(viewerId)) {
      isMember = true;
      myRole = db.groupOwnersByGroupId.get(row.id) === viewerId ? "owner" : "member";
    }
  }

  return { ...row, memberCount, isMember, myRole };
}

function shouldExposeInviteCode(row: GroupRecord, viewerId?: string, isMember?: boolean, myRole?: GroupRecord["myRole"]): string | undefined {
  if (row.visibility !== "private" || !row.inviteCode) return undefined;
  if (!viewerId || !isMember) return undefined;
  if (myRole === "owner" || row.creatorId === viewerId) return row.inviteCode;
  return undefined;
}

function mapPgRow(r: Record<string, unknown>): GroupRecord {
  return {
    id: r.id as string,
    name: r.name as string,
    description: (r.description as string) ?? undefined,
    creatorId: r.creator_id as string,
    visibility: (r.visibility as GroupRecord["visibility"]) ?? "public",
    inviteCode: (r.invite_code as string) ?? undefined,
    createdAt: new Date(r.created_at as string).toISOString(),
    updatedAt: new Date(r.updated_at as string).toISOString(),
  };
}

export async function createGroup(
  userId: string,
  name: string,
  description?: string,
  visibility: "public" | "private" = "public",
): Promise<GroupRecord> {
  const trimmed = name.trim();
  if (!trimmed) throw new Error("group_name_empty");
  const id = uuid();
  const now = new Date().toISOString();
  const inviteCode = visibility === "private" ? generateInviteCode() : undefined;
  const record: GroupRecord = {
    id,
    name: trimmed,
    description: description?.trim() || undefined,
    creatorId: userId,
    visibility,
    inviteCode,
    createdAt: now,
    updatedAt: now,
  };

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO fellowship_groups (id, name, description, creator_id, visibility, invite_code, created_at, updated_at)
       VALUES ($1,$2,$3,$4,$5,$6,$7,$7)`,
      [id, trimmed, description?.trim() ?? null, userId, visibility, inviteCode ?? null, now],
    );
    await pool.query(
      `INSERT INTO group_members (group_id, user_id, role) VALUES ($1,$2,'owner')`,
      [id, userId],
    );
  } else {
    db.groupsById.set(id, record);
    db.groupMembersByGroupId.set(id, new Set([userId]));
    db.groupOwnersByGroupId.set(id, userId);
  }

  return enrichGroup(record, userId);
}

export async function getGroup(groupId: string, viewerId?: string): Promise<GroupRecord | null> {
  const pool = getPool();
  let row: GroupRecord | null = null;

  if (pool) {
    const res = await pool.query(`SELECT * FROM fellowship_groups WHERE id = $1`, [groupId]);
    if (res.rows.length === 0) return null;
    row = mapPgRow(res.rows[0]);
  } else {
    row = db.groupsById.get(groupId) ?? null;
  }
  if (!row) return null;
  if (row.visibility === "private" && viewerId && !(await isGroupMember(groupId, viewerId))) {
    return null;
  }
  const enriched = await enrichGroup(row, viewerId);
  return {
    ...enriched,
    inviteCode: shouldExposeInviteCode(row, viewerId, enriched.isMember, enriched.myRole),
  };
}

export async function listGroupsForUser(userId: string): Promise<{
  mine: GroupRecord[];
  discover: GroupRecord[];
}> {
  const pool = getPool();
  const mine: GroupRecord[] = [];
  const discover: GroupRecord[] = [];

  if (pool) {
    const myRes = await pool.query(
      `SELECT g.* FROM fellowship_groups g
       INNER JOIN group_members gm ON gm.group_id = g.id
       WHERE gm.user_id = $1
       ORDER BY g.updated_at DESC`,
      [userId],
    );
    for (const r of myRes.rows) {
      mine.push(await enrichGroup(mapPgRow(r), userId));
    }

    const discRes = await pool.query(
      `SELECT g.* FROM fellowship_groups g
       WHERE g.visibility = 'public'
         AND NOT EXISTS (
           SELECT 1 FROM group_members gm WHERE gm.group_id = g.id AND gm.user_id = $1
         )
       ORDER BY g.created_at DESC LIMIT 50`,
      [userId],
    );
    for (const r of discRes.rows) {
      discover.push(await enrichGroup(mapPgRow(r), userId));
    }
  } else {
    for (const g of db.groupsById.values()) {
      const members = db.groupMembersByGroupId.get(g.id) ?? new Set();
      const enriched = await enrichGroup(g, userId);
      if (members.has(userId)) mine.push(enriched);
      else if (g.visibility === "public") discover.push(enriched);
    }
  }

  return { mine, discover };
}

export async function listGroupMemberIds(groupId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(`SELECT user_id FROM group_members WHERE group_id = $1`, [groupId]);
    return res.rows.map((r) => r.user_id as string);
  }
  return [...(db.groupMembersByGroupId.get(groupId) ?? new Set())];
}

export async function joinGroup(
  groupId: string,
  userId: string,
  joinerName?: string,
  inviteCode?: string,
): Promise<GroupRecord> {
  const pool = getPool();
  let groupRow: GroupRecord | null = null;

  if (pool) {
    const res = await pool.query(`SELECT * FROM fellowship_groups WHERE id = $1`, [groupId]);
    if (res.rows.length > 0) groupRow = mapPgRow(res.rows[0]);
  } else {
    groupRow = db.groupsById.get(groupId) ?? null;
  }

  if (!groupRow) throw new Error("group_not_found");
  const alreadyMember = await isGroupMember(groupId, userId);
  if (alreadyMember) return (await getGroup(groupId, userId))!;

  if (groupRow.visibility === "private") {
    const normalized = inviteCode?.trim().toUpperCase();
    if (!normalized || normalized !== groupRow.inviteCode?.toUpperCase()) {
      throw new Error("group_private");
    }
  }

  if (pool) {
    await pool.query(
      `INSERT INTO group_members (group_id, user_id, role) VALUES ($1,$2,'member') ON CONFLICT DO NOTHING`,
      [groupId, userId],
    );
    await pool.query(`UPDATE fellowship_groups SET updated_at = NOW() WHERE id = $1`, [groupId]);
  } else {
    const members = db.groupMembersByGroupId.get(groupId) ?? new Set();
    members.add(userId);
    db.groupMembersByGroupId.set(groupId, members);
  }

  const updated = await getGroup(groupId, userId);
  if (!updated) throw new Error("group_not_found");

  if (updated.creatorId !== userId) {
    const joiner = await userStore.getUserById(userId);
    const label = siblingLabel(joiner?.gender);
    const name = joinerName || joiner?.username || "Someone";
    await createNotification({
      userId: updated.creatorId,
      type: "group_join",
      actorId: userId,
      actorName: name,
      targetId: groupId,
      body: `${label} ${name} joined ${updated.name}`,
    });
  }

  return updated;
}

export async function joinGroupByInviteCode(
  code: string,
  userId: string,
  joinerName?: string,
): Promise<GroupRecord> {
  const normalized = code.trim().toUpperCase();
  if (!normalized) throw new Error("invite_code_invalid");

  const pool = getPool();
  let groupRow: GroupRecord | null = null;

  if (pool) {
    const res = await pool.query(`SELECT * FROM fellowship_groups WHERE UPPER(invite_code) = $1`, [normalized]);
    if (res.rows.length > 0) groupRow = mapPgRow(res.rows[0]);
  } else {
    for (const g of db.groupsById.values()) {
      if (g.inviteCode?.toUpperCase() === normalized) {
        groupRow = g;
        break;
      }
    }
  }

  if (!groupRow) throw new Error("invite_code_invalid");
  return joinGroup(groupRow.id, userId, joinerName, normalized);
}

export async function regenerateGroupInviteCode(groupId: string, userId: string): Promise<GroupRecord> {
  const group = await getGroup(groupId, userId);
  if (!group) throw new Error("group_not_found");
  if (group.visibility !== "private") throw new Error("group_not_private");
  if (group.myRole !== "owner" && group.creatorId !== userId) throw new Error("forbidden");

  const newCode = generateInviteCode();
  const pool = getPool();
  if (pool) {
    await pool.query(
      `UPDATE fellowship_groups SET invite_code = $1, updated_at = NOW() WHERE id = $2`,
      [newCode, groupId],
    );
  } else {
    const g = db.groupsById.get(groupId);
    if (g) db.groupsById.set(groupId, { ...g, inviteCode: newCode });
  }

  const updated = await getGroup(groupId, userId);
  if (!updated) throw new Error("group_not_found");
  return updated;
}

export async function leaveGroup(groupId: string, userId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    const roleRes = await pool.query(
      `SELECT role FROM group_members WHERE group_id = $1 AND user_id = $2`,
      [groupId, userId],
    );
    if (roleRes.rows[0]?.role === "owner") {
      const cnt = await pool.query(
        `SELECT COUNT(*)::int AS cnt FROM group_members WHERE group_id = $1`,
        [groupId],
      );
      if ((cnt.rows[0]?.cnt ?? 0) <= 1) throw new Error("owner_cannot_leave_alone");
    }
    await pool.query(`DELETE FROM group_members WHERE group_id = $1 AND user_id = $2`, [
      groupId,
      userId,
    ]);
    return;
  }

  const members = db.groupMembersByGroupId.get(groupId);
  if (!members) return;
  if (db.groupOwnersByGroupId.get(groupId) === userId && members.size <= 1) {
    throw new Error("owner_cannot_leave_alone");
  }
  members.delete(userId);
}

export async function getGroupName(groupId: string): Promise<string | undefined> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(`SELECT name FROM fellowship_groups WHERE id = $1`, [groupId]);
    return res.rows[0]?.name as string | undefined;
  }
  return db.groupsById.get(groupId)?.name;
}
