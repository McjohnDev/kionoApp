import { v4 as uuid } from "uuid";
import { config } from "../config";
import { ensureRedisConnected } from "../db/redis";
import { getPool } from "../db/pool";
import { OtpChallenge } from "../common/memory-store";
import { normalizePhoneE164 } from "../common/phone";

const OTP_PREFIX = "otp:challenge:";
const RESEND_PREFIX = "otp:resend:";

export async function checkResendRateLimit(phoneE164: string): Promise<void> {
  const redis = await ensureRedisConnected();
  if (redis) {
    const key = `${RESEND_PREFIX}${phoneE164}`;
    const count = await redis.incr(key);
    if (count === 1) {
      await redis.expire(key, 3600);
    }
    if (count > config.otpResendMaxPerHour) {
      throw new Error("resend_rate_limit");
    }
    return;
  }
  // Without Redis, cooldown on challenge is enforced in auth-service
}

export async function saveOtpChallenge(challenge: OtpChallenge): Promise<void> {
  const redis = await ensureRedisConnected();
  if (redis) {
    const ttlSec = Math.max(1, Math.ceil((challenge.expiresAt - Date.now()) / 1000));
    await redis.set(
      `${OTP_PREFIX}${challenge.id}`,
      JSON.stringify(challenge),
      "EX",
      ttlSec,
    );
    return;
  }

  const pool = getPool();
  if (pool) {
    await pool.query(
      `INSERT INTO otp_challenges (
        id, phone_e164, otp_hash, expires_at, resend_available_at,
        attempts_used, max_attempts, is_consumed, locked_until,
        age_attested, guidelines_accepted
      ) VALUES ($1,$2,$3,to_timestamp($4/1000.0),to_timestamp($5/1000.0),$6,$7,$8,
        CASE WHEN $9::bigint IS NULL THEN NULL ELSE to_timestamp($9::bigint / 1000.0) END,$10,$11)
      ON CONFLICT (id) DO UPDATE SET
        otp_hash = EXCLUDED.otp_hash,
        expires_at = EXCLUDED.expires_at,
        resend_available_at = EXCLUDED.resend_available_at,
        attempts_used = EXCLUDED.attempts_used,
        locked_until = EXCLUDED.locked_until,
        is_consumed = EXCLUDED.is_consumed,
        age_attested = EXCLUDED.age_attested,
        guidelines_accepted = EXCLUDED.guidelines_accepted`,
      [
        challenge.id,
        normalizePhoneE164(challenge.phone || ""),
        challenge.otpHash,
        challenge.expiresAt,
        challenge.resendAvailableAt,
        challenge.attemptsUsed,
        challenge.maxAttempts,
        challenge.isConsumed,
        challenge.lockedUntil ?? null,
        challenge.ageAttested === true,
        challenge.guidelinesAccepted === true,
      ],
    );
    return;
  }

  const { db } = await import("../common/memory-store");
  db.otpById.set(challenge.id, challenge);
}

export async function getOtpChallenge(challengeId: string): Promise<OtpChallenge | null> {
  const redis = await ensureRedisConnected();
  if (redis) {
    const raw = await redis.get(`${OTP_PREFIX}${challengeId}`);
    if (!raw) return null;
    return JSON.parse(raw) as OtpChallenge;
  }

  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id, phone_e164, otp_hash, 
        EXTRACT(EPOCH FROM expires_at)*1000 AS expires_at,
        EXTRACT(EPOCH FROM resend_available_at)*1000 AS resend_available_at,
        attempts_used, max_attempts, is_consumed,
        EXTRACT(EPOCH FROM locked_until)*1000 AS locked_until,
        age_attested, guidelines_accepted
       FROM otp_challenges WHERE id = $1`,
      [challengeId],
    );
    if (res.rows.length === 0) return null;
    const r = res.rows[0];
    return {
      id: r.id,
      phone: r.phone_e164,
      otpHash: r.otp_hash,
      expiresAt: Number(r.expires_at),
      resendAvailableAt: Number(r.resend_available_at),
      attemptsUsed: r.attempts_used,
      maxAttempts: r.max_attempts,
      isConsumed: r.is_consumed,
      lockedUntil: r.locked_until ? Number(r.locked_until) : undefined,
      ageAttested: r.age_attested,
      guidelinesAccepted: r.guidelines_accepted,
    };
  }

  const { db } = await import("../common/memory-store");
  return db.otpById.get(challengeId) ?? null;
}

export async function findActiveChallengeByPhone(phone: string): Promise<OtpChallenge | null> {
  const phoneE164 = normalizePhoneE164(phone);
  const now = Date.now();

  const redis = await ensureRedisConnected();
  if (redis) {
    // Scan is expensive; rely on cooldown in phoneStart via PG/memory path when only redis for otp blob
    // Store phone->challengeId mapping
    const id = await redis.get(`otp:phone:${phoneE164}`);
    if (!id) return null;
    const c = await getOtpChallenge(id);
    if (c && !c.isConsumed && c.expiresAt > now) return c;
    return null;
  }

  const pool = getPool();
  if (pool) {
    const res = await pool.query(
      `SELECT id FROM otp_challenges
       WHERE phone_e164 = $1 AND is_consumed = FALSE AND expires_at > NOW()
       ORDER BY created_at DESC LIMIT 1`,
      [phoneE164],
    );
    if (res.rows.length === 0) return null;
    return getOtpChallenge(res.rows[0].id);
  }

  const { db } = await import("../common/memory-store");
  return (
    [...db.otpById.values()].find(
      (c) => c.phone === phoneE164 && !c.isConsumed && c.expiresAt > now,
    ) ?? null
  );
}

export async function linkPhoneToChallenge(phone: string, challengeId: string): Promise<void> {
  const redis = await ensureRedisConnected();
  if (redis) {
    await redis.set(`otp:phone:${normalizePhoneE164(phone)}`, challengeId, "EX", config.otpTtlSeconds);
  }
}
