import crypto from "crypto";
import fs from "fs";
import path from "path";
import { v4 as uuid } from "uuid";
import jwt from "jsonwebtoken";
import { config } from "../config";
import { OtpChallenge } from "../common/memory-store";
import { Preferences, UserRecord } from "../common/types";
import { validateAndNormalizePhoneE164 } from "../common/phone";
import * as otpStore from "./otp-store";
import * as userStore from "./user-store";
import * as twoFa from "./two-fa-service";

const ACCESS_TOKEN_TTL_SECONDS = 15 * 60;
const REFRESH_TOKEN_TTL_SECONDS = 7 * 24 * 60 * 60;
const OTP_TTL_MS = config.otpTtlSeconds * 1000;
const RESEND_COOLDOWN_MS = 60 * 1000;
const OTP_MAX_ATTEMPTS = 5;
const OTP_LOCK_MS = 15 * 60 * 1000;

function hashText(value: string): string {
  return crypto.createHash("sha256").update(value).digest("hex");
}

function createOtpCode(): string {
  if (config.isTest) return "123456";
  return String(Math.floor(100000 + Math.random() * 900000));
}

async function createSession(user: UserRecord, deviceName: string, tokenFamilyId?: string) {
  await userStore.enforceDeviceLimit(user.id);
  const prefs = await userStore.getPreferences(user.id);
  const freshUser = (await userStore.getUserById(user.id)) ?? user;

  const familyId = tokenFamilyId ?? uuid();
  const sessionId = uuid();

  const accessToken = jwt.sign(
    { sub: user.id, sid: sessionId },
    config.jwtSecret,
    { expiresIn: ACCESS_TOKEN_TTL_SECONDS },
  );
  const refreshToken = jwt.sign(
    { sub: user.id, sid: sessionId, rtid: uuid(), tfid: familyId },
    config.jwtSecret,
    { expiresIn: REFRESH_TOKEN_TTL_SECONDS },
  );

  await userStore.saveSession({
    id: sessionId,
    userId: user.id,
    refreshTokenHash: hashText(refreshToken),
    tokenFamilyId: familyId,
    isRevoked: false,
    deviceName,
    expiresAt: Date.now() + REFRESH_TOKEN_TTL_SECONDS * 1000,
  });

  return {
    accessToken,
    refreshToken,
    expiresInSeconds: ACCESS_TOKEN_TTL_SECONDS,
    onboardingCompleted: !!freshUser.onboardingCompletedAt,
    preferences: prefs,
    user: {
      id: freshUser.id,
      email: freshUser.email ?? "",
      phone: freshUser.phone,
      username: freshUser.username,
      avatarUrl: freshUser.avatarUrl,
      bio: freshUser.bio,
      gender: freshUser.gender ?? null,
      createdAt: freshUser.createdAt,
    },
  };
}

export async function registerResend(challengeId: string) {
  const challenge = await otpStore.getOtpChallenge(challengeId);
  const now = Date.now();
  if (!challenge || challenge.isConsumed || challenge.expiresAt <= now) {
    throw new Error("challenge_invalid");
  }
  if (challenge.lockedUntil && challenge.lockedUntil > now) {
    throw new Error("challenge_locked");
  }
  if (challenge.resendAvailableAt > now) {
    throw new Error("resend_cooldown");
  }

  if (challenge.phone) {
    await otpStore.checkResendRateLimit(challenge.phone);
  }

  const otpCode = createOtpCode();
  challenge.otpHash = hashText(otpCode);
  challenge.resendAvailableAt = now + RESEND_COOLDOWN_MS;
  challenge.expiresAt = now + OTP_TTL_MS;
  await otpStore.saveOtpChallenge(challenge);

  console.log(`[local-dev] OTP resent for ${challenge.phone}: ${otpCode}`);
  await userStore.pushAuthEvent("otp_challenge_resent", { phone: challenge.phone });
}

/**
 * Start phone OTP challenge (register-phone).
 */
export async function phoneStart(
  phone: string,
  options?: { ageAttested?: boolean; guidelinesAccepted?: boolean },
) {
  const phoneE164 = validateAndNormalizePhoneE164(phone);
  const now = Date.now();

  const isRegistration =
    options?.ageAttested === true && options?.guidelinesAccepted === true;
  const existingUser = !!(await userStore.getUserByPhone(phoneE164));

  if (isRegistration && existingUser) {
    throw new Error("phone_already_registered");
  }
  if (!isRegistration && !existingUser) {
    throw new Error("phone_not_registered");
  }

  const existingChallenge = await otpStore.findActiveChallengeByPhone(phoneE164);
  if (existingChallenge && !existingChallenge.isConsumed) {
    existingChallenge.isConsumed = true;
    await otpStore.saveOtpChallenge(existingChallenge);
  }

  await otpStore.checkResendRateLimit(phoneE164);

  const otpCode = createOtpCode();
  const challengeId = uuid();

  const challenge: OtpChallenge = {
    id: challengeId,
    phone: phoneE164,
    ageAttested: options?.ageAttested === true,
    guidelinesAccepted: options?.guidelinesAccepted === true,
    otpHash: hashText(otpCode),
    expiresAt: now + OTP_TTL_MS,
    resendAvailableAt: now + RESEND_COOLDOWN_MS,
    attemptsUsed: 0,
    maxAttempts: OTP_MAX_ATTEMPTS,
    isConsumed: false,
  };

  await otpStore.saveOtpChallenge(challenge);
  await otpStore.linkPhoneToChallenge(phoneE164, challengeId);

  console.log(`[local-dev] OTP for ${phoneE164}: ${otpCode}`);
  if (config.isDevelopment && !config.isTest) {
    const otpLogPath = path.join(process.cwd(), "dev-otp.log");
    fs.appendFileSync(
      otpLogPath,
      `${new Date().toISOString()} OTP for ${phoneE164}: ${otpCode}\n`,
      "utf8",
    );
  }
  await userStore.pushAuthEvent("otp_challenge_requested", { phone: phoneE164 });

  return {
    challengeId,
    expiresAt: new Date(now + OTP_TTL_MS).toISOString(),
    resendAvailableAt: new Date(now + RESEND_COOLDOWN_MS).toISOString(),
    existingUser,
  };
}

export async function cancelChallenge(challengeId: string): Promise<void> {
  const challenge = await otpStore.getOtpChallenge(challengeId);
  if (challenge && !challenge.isConsumed) {
    challenge.isConsumed = true;
    await otpStore.saveOtpChallenge(challenge);
  }
}

export async function phoneVerify(
  challengeId: string,
  otpCode: string,
  deviceName: string,
  options?: { ageAttested?: boolean; guidelinesAccepted?: boolean; totpCode?: string },
) {
  const now = Date.now();
  const challenge = await otpStore.getOtpChallenge(challengeId);

  if (!challenge || challenge.isConsumed || challenge.expiresAt <= now) {
    await userStore.pushAuthEvent("otp_challenge_failed", { metadata: { reason: "expired_or_missing" } });
    throw new Error("challenge_invalid");
  }
  if (challenge.lockedUntil && challenge.lockedUntil > now) {
    throw new Error("challenge_locked");
  }
  if (challenge.otpHash !== hashText(otpCode)) {
    challenge.attemptsUsed += 1;
    if (challenge.attemptsUsed >= challenge.maxAttempts) {
      challenge.lockedUntil = now + OTP_LOCK_MS;
      await userStore.pushAuthEvent("otp_challenge_locked", { phone: challenge.phone });
    }
    await otpStore.saveOtpChallenge(challenge);
    await userStore.pushAuthEvent("otp_challenge_failed", { phone: challenge.phone });
    throw new Error("otp_invalid");
  }

  const phone = challenge.phone!;
  const verifyAgeAttested = challenge.ageAttested === true || options?.ageAttested === true;
  const verifyGuidelines =
    challenge.guidelinesAccepted === true || options?.guidelinesAccepted === true;

  let user = await userStore.getUserByPhone(phone);

  if (!user) {
    if (!verifyAgeAttested) {
      await userStore.pushAuthEvent("registration_blocked", {
        phone,
        metadata: { reason: "age_not_attested" },
      });
      throw new Error("age_not_attested");
    }
    if (!verifyGuidelines) {
      await userStore.pushAuthEvent("registration_blocked", {
        phone,
        metadata: { reason: "guidelines_not_accepted" },
      });
      throw new Error("guidelines_not_accepted");
    }

    const attestedAt = new Date().toISOString();
    const defaultUsername = `user${phone.replace(/\D/g, "").slice(-4)}`;
    user = {
      id: uuid(),
      phone,
      username: defaultUsername,
      ageAttestedAt: attestedAt,
      communityGuidelinesAcceptedAt: attestedAt,
      createdAt: attestedAt,
    };
    await userStore.createUser(user);

    const defaultPrefs: Preferences = {
      language: "en",
      denomination: "non_denom",
      interests: [],
      updatedAt: attestedAt,
    };
    await userStore.setPreferences(user.id, defaultPrefs);

    await userStore.pushAuthEvent("register_success", { userId: user.id, phone });
  } else {
    await twoFa.verifyLoginTotp(user.id, options?.totpCode ?? "");
    await userStore.pushAuthEvent("login_success", { userId: user.id, phone });
  }

  challenge.isConsumed = true;
  if (verifyAgeAttested) challenge.ageAttested = true;
  if (verifyGuidelines) challenge.guidelinesAccepted = true;
  await otpStore.saveOtpChallenge(challenge);

  return createSession(user, deviceName);
}

export async function refresh(refreshToken: string, _deviceName: string) {
  const decoded = jwt.verify(refreshToken, config.jwtSecret) as {
    sub: string;
    sid: string;
    tfid: string;
  };
  const current = await userStore.getSession(decoded.sid);
  if (!current || current.isRevoked || current.refreshTokenHash !== hashText(refreshToken)) {
    await userStore.revokeSessionsByFamily(decoded.tfid);
    throw new Error("refresh_invalid");
  }
  current.isRevoked = true;
  await userStore.updateSession(current);

  const user = await userStore.getUserById(current.userId);
  if (!user) {
    throw new Error("user_not_found");
  }
  return createSession(user, _deviceName, current.tokenFamilyId);
}

export async function logout(sessionId: string) {
  const session = await userStore.getSession(sessionId);
  if (session) {
    session.isRevoked = true;
    await userStore.updateSession(session);
  }
}

export async function logoutAll(userId: string) {
  await userStore.revokeAllSessionsForUser(userId);
}
