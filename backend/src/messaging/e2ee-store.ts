import { getPool } from "../db/pool";
import { db } from "../common/memory-store";

export async function upsertPublicKey(userId: string, publicKeyB64: string): Promise<void> {
  if (!publicKeyB64 || publicKeyB64.length < 16) throw new Error("invalid_public_key");
  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO user_e2ee_keys (user_id, public_key_b64, updated_at)
       VALUES ($1, $2, NOW())
       ON CONFLICT (user_id) DO UPDATE SET public_key_b64 = $2, updated_at = NOW()`,
      [userId, publicKeyB64],
    );
    return;
  }
  db.e2eePublicKeysByUserId.set(userId, publicKeyB64);
}

export async function getPublicKey(userId: string): Promise<string | null> {
  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT public_key_b64 FROM user_e2ee_keys WHERE user_id = $1`,
      [userId],
    );
    return res.rows.length > 0 ? (res.rows[0].public_key_b64 as string) : null;
  }
  return db.e2eePublicKeysByUserId.get(userId) ?? null;
}
