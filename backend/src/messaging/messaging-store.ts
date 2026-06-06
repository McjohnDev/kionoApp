import { v4 as uuid } from "uuid";
import { getPool } from "../db/pool";
import { db } from "../common/memory-store";
import * as userStore from "../auth/user-store";
import { ConversationRecord, ConversationType, MessageRecord, SendMessageInput } from "./messaging-types";
import { emitConversationUpdated, emitNewMessage } from "./messaging-realtime";

function memberKey(a: string, b: string): string {
  return [a, b].sort().join(":");
}

function rowToMessage(r: Record<string, unknown>, senderName?: string): MessageRecord {
  const isE2ee = r.is_e2ee === true;
  return {
    id: r.id as string,
    conversationId: r.conversation_id as string,
    senderId: r.sender_id as string,
    senderName,
    content: (r.content as string) ?? "",
    createdAt: new Date(r.created_at as string).toISOString(),
    isE2ee,
    ciphertextB64: (r.ciphertext_b64 as string) ?? undefined,
    nonceB64: (r.nonce_b64 as string) ?? undefined,
  };
}

export async function getConversationMemberIds(conversationId: string): Promise<string[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT user_id FROM conversation_members WHERE conversation_id = $1`,
      [conversationId],
    );
    return res.rows.map((r) => r.user_id as string);
  }
  return db.conversationsById.get(conversationId)?.memberIds ?? [];
}

export async function listConversations(userId: string): Promise<ConversationRecord[]> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT c.id, c.type, c.title, c.created_at, c.updated_at
       FROM conversations c
       INNER JOIN conversation_members m ON m.conversation_id = c.id
       WHERE m.user_id = $1
       ORDER BY c.updated_at DESC`,
      [userId],
    );
    const out: ConversationRecord[] = [];
    for (const row of res.rows) {
      const members = await pool.query(
        `SELECT user_id FROM conversation_members WHERE conversation_id = $1`,
        [row.id],
      );
      const memberIds = members.rows.map((r) => r.user_id as string);
      const last = await pool.query(
        `SELECT id, conversation_id, sender_id, content, created_at
         FROM messages WHERE conversation_id = $1 ORDER BY created_at DESC LIMIT 1`,
        [row.id],
      );
      let lastMessage: MessageRecord | undefined;
      if (last.rows.length > 0) {
        const m = last.rows[0];
        const sender = await userStore.getUserById(m.sender_id as string);
        lastMessage = rowToMessage(m, sender?.username || sender?.phone || "Member");
      }
      out.push({
        id: row.id as string,
        type: row.type as ConversationType,
        title: (row.title as string) ?? undefined,
        memberIds,
        lastMessage,
        createdAt: new Date(row.created_at as string).toISOString(),
        updatedAt: new Date(row.updated_at as string).toISOString(),
      });
    }
    return out;
  }

  const list: ConversationRecord[] = [];
  for (const c of db.conversationsById.values()) {
    if (!c.memberIds.includes(userId)) continue;
    const msgs = db.messagesByConversationId.get(c.id) ?? [];
    const last = msgs.length > 0 ? msgs[msgs.length - 1] : null;
    let lastMessage: MessageRecord | undefined;
    if (last) {
      const sender = await userStore.getUserById(last.senderId);
      lastMessage = {
        ...last,
        senderName: sender?.username || sender?.phone || "Member",
      };
    }
    list.push({ ...c, lastMessage });
  }
  list.sort((a, b) => b.updatedAt.localeCompare(a.updatedAt));
  return list;
}

export async function findDirectConversation(
  userId: string,
  otherUserId: string,
): Promise<ConversationRecord | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT c.id FROM conversations c
       INNER JOIN conversation_members m1 ON m1.conversation_id = c.id AND m1.user_id = $1
       INNER JOIN conversation_members m2 ON m2.conversation_id = c.id AND m2.user_id = $2
       WHERE c.type = 'direct' LIMIT 1`,
      [userId, otherUserId],
    );
    if (res.rows.length === 0) return null;
    const convs = await listConversations(userId);
    return convs.find((c) => c.id === res.rows[0].id) ?? null;
  }

  for (const c of db.conversationsById.values()) {
    if (c.type !== "direct") continue;
    if (c.memberIds.includes(userId) && c.memberIds.includes(otherUserId)) {
      const msgs = db.messagesByConversationId.get(c.id) ?? [];
      const lastMsg = msgs.length > 0 ? msgs[msgs.length - 1] : null;
      return {
        ...c,
        lastMessage: lastMsg
          ? { ...lastMsg, senderName: undefined }
          : undefined,
      };
    }
  }
  return null;
}

export async function createDirectConversation(
  userId: string,
  participantUserId: string,
): Promise<ConversationRecord> {
  if (userId === participantUserId) throw new Error("cannot_message_self");
  const other = await userStore.getUserById(participantUserId);
  if (!other) throw new Error("user_not_found");

  const existing = await findDirectConversation(userId, participantUserId);
  if (existing) return existing;

  const id = uuid();
  const now = new Date().toISOString();
  const pool = getPool();

  if (pool) {
    await pool.query(
      `INSERT INTO conversations (id, type, title, created_at, updated_at) VALUES ($1,'direct',NULL,$2,$2)`,
      [id, now],
    );
    await pool.query(
      `INSERT INTO conversation_members (conversation_id, user_id) VALUES ($1,$2),($1,$3)`,
      [id, userId, participantUserId],
    );
  } else {
    db.conversationsById.set(id, {
      id,
      type: "direct",
      memberIds: [userId, participantUserId],
      createdAt: now,
      updatedAt: now,
    });
    db.messagesByConversationId.set(id, []);
  }

  const title = other.username || other.phone || "Chat";
  return {
    id,
    type: "direct",
    title,
    memberIds: [userId, participantUserId],
    createdAt: now,
    updatedAt: now,
  };
}

export async function listMessages(
  conversationId: string,
  userId: string,
  limit = 50,
): Promise<MessageRecord[]> {
  await assertMember(conversationId, userId);
  const pool = getPool();

  if (pool) {
    const res = await pool.query(
      `SELECT id, conversation_id, sender_id, content, created_at, is_e2ee, ciphertext_b64, nonce_b64
       FROM messages WHERE conversation_id = $1
       ORDER BY created_at ASC LIMIT $2`,
      [conversationId, limit],
    );
    const out: MessageRecord[] = [];
    for (const row of res.rows) {
      const sender = await userStore.getUserById(row.sender_id as string);
      out.push(rowToMessage(row, sender?.username || sender?.phone || "Member"));
    }
    return out;
  }

  return (db.messagesByConversationId.get(conversationId) ?? []).map((m) => ({
    ...m,
    senderName: undefined,
  }));
}

export async function sendMessage(
  conversationId: string,
  senderId: string,
  input: SendMessageInput | string,
): Promise<MessageRecord> {
  await assertMember(conversationId, senderId);
  const body: SendMessageInput = typeof input === "string" ? { content: input } : input;

  const isE2ee = body.isE2ee === true && !!body.ciphertextB64 && !!body.nonceB64;
  const trimmed = (body.content ?? "").trim();
  if (!isE2ee && !trimmed) throw new Error("message_empty");

  const id = uuid();
  const now = new Date().toISOString();
  const pool = getPool();
  const storedContent = isE2ee ? "[e2ee]" : trimmed;

  if (pool) {
    await pool.query(
      `INSERT INTO messages (
        id, conversation_id, sender_id, content, created_at, is_e2ee, ciphertext_b64, nonce_b64
      ) VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
      [
        id,
        conversationId,
        senderId,
        storedContent,
        now,
        isE2ee,
        isE2ee ? body.ciphertextB64 : null,
        isE2ee ? body.nonceB64 : null,
      ],
    );
    await pool.query(`UPDATE conversations SET updated_at = $2 WHERE id = $1`, [conversationId, now]);
  } else {
    const msg = {
      id,
      conversationId,
      senderId,
      content: storedContent,
      createdAt: now,
      isE2ee,
      ciphertextB64: body.ciphertextB64,
      nonceB64: body.nonceB64,
    };
    const list = db.messagesByConversationId.get(conversationId) ?? [];
    list.push(msg);
    db.messagesByConversationId.set(conversationId, list);
    const conv = db.conversationsById.get(conversationId);
    if (conv) {
      conv.updatedAt = now;
      db.conversationsById.set(conversationId, conv);
    }
  }

  const sender = await userStore.getUserById(senderId);
  const record: MessageRecord = {
    id,
    conversationId,
    senderId,
    senderName: sender?.username || sender?.phone || "Member",
    content: storedContent,
    createdAt: now,
    isE2ee,
    ciphertextB64: body.ciphertextB64,
    nonceB64: body.nonceB64,
  };

  const memberIds = await getConversationMemberIds(conversationId);
  emitNewMessage(memberIds, record);
  emitConversationUpdated(memberIds, conversationId);

  return record;
}

async function assertMember(conversationId: string, userId: string): Promise<void> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT 1 FROM conversation_members WHERE conversation_id = $1 AND user_id = $2`,
      [conversationId, userId],
    );
    if (res.rows.length === 0) throw new Error("conversation_not_found");
    return;
  }
  const conv = db.conversationsById.get(conversationId);
  if (!conv || !conv.memberIds.includes(userId)) throw new Error("conversation_not_found");
}

export function directConversationKey(userId: string, otherUserId: string): string {
  return memberKey(userId, otherUserId);
}
