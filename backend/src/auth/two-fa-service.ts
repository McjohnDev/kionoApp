import { authenticator } from "otplib";
import { config } from "../config";
import * as userStore from "./user-store";

authenticator.options = { window: 1 };

export interface TwoFaSetupResult {
  secret: string;
  otpauthUrl: string;
  issuer: string;
}

export async function setupTwoFa(userId: string): Promise<TwoFaSetupResult> {
  const user = await userStore.getUserById(userId);
  if (!user) throw new Error("user_not_found");

  const secret = authenticator.generateSecret();
  await userStore.setTotpSecret(userId, secret, false);

  const label = user.phone ?? user.id;
  const otpauthUrl = authenticator.keyuri(label, config.twoFaIssuer, secret);

  return { secret, otpauthUrl, issuer: config.twoFaIssuer };
}

export async function verifyAndEnableTwoFa(userId: string, totpCode: string): Promise<void> {
  const secret = await userStore.getTotpSecret(userId);
  if (!secret) throw new Error("two_fa_not_setup");

  if (!authenticator.verify({ token: totpCode, secret })) {
    throw new Error("two_fa_invalid");
  }

  await userStore.setTotpSecret(userId, secret, true);
  await userStore.pushAuthEvent("two_fa_enabled", { userId });
}

export async function disableTwoFa(userId: string, totpCode: string): Promise<void> {
  const enabled = await userStore.isTwoFaEnabled(userId);
  if (!enabled) throw new Error("two_fa_not_enabled");

  const secret = await userStore.getTotpSecret(userId);
  if (!secret || !authenticator.verify({ token: totpCode, secret })) {
    throw new Error("two_fa_invalid");
  }

  await userStore.clearTwoFa(userId);
  await userStore.pushAuthEvent("two_fa_disabled", { userId });
}

export async function verifyLoginTotp(userId: string, totpCode: string): Promise<void> {
  const enabled = await userStore.isTwoFaEnabled(userId);
  if (!enabled) return;

  if (!totpCode) throw new Error("two_fa_required");

  const secret = await userStore.getTotpSecret(userId);
  if (!secret || !authenticator.verify({ token: totpCode, secret })) {
    throw new Error("two_fa_invalid");
  }
}

export async function getTwoFaStatus(userId: string): Promise<{ enabled: boolean; pendingSetup: boolean }> {
  const secret = await userStore.getTotpSecret(userId);
  const enabled = await userStore.isTwoFaEnabled(userId);
  return { enabled, pendingSetup: Boolean(secret) && !enabled };
}
