import fs from "fs";
import admin from "firebase-admin";
import * as pushStore from "./push-store";

let initialized = false;

export interface PushPayload {
  title: string;
  body: string;
  data?: Record<string, string>;
}

function loadServiceAccount(): admin.ServiceAccount | null {
  const inline = process.env.FIREBASE_SERVICE_ACCOUNT_JSON?.trim();
  if (inline) {
    try {
      return JSON.parse(inline) as admin.ServiceAccount;
    } catch {
      console.warn("[push] FIREBASE_SERVICE_ACCOUNT_JSON is not valid JSON");
      return null;
    }
  }

  const path = process.env.FIREBASE_SERVICE_ACCOUNT_PATH?.trim();
  if (path && fs.existsSync(path)) {
    try {
      return JSON.parse(fs.readFileSync(path, "utf8")) as admin.ServiceAccount;
    } catch {
      console.warn("[push] Failed to read FIREBASE_SERVICE_ACCOUNT_PATH");
      return null;
    }
  }

  return null;
}

export function isFcmConfigured(): boolean {
  return loadServiceAccount() != null;
}

export function initFcm(): boolean {
  if (initialized) return true;
  const account = loadServiceAccount();
  if (!account) return false;

  try {
    admin.initializeApp({
      credential: admin.credential.cert(account),
    });
    initialized = true;
    return true;
  } catch (err) {
    console.warn("[push] Firebase Admin init failed:", err);
    return false;
  }
}

export async function sendPushToUser(userId: string, payload: PushPayload): Promise<void> {
  if (!initFcm()) return;

  const tokens = await pushStore.listPushTokensForUser(userId);
  if (tokens.length === 0) return;

  const message: admin.messaging.MulticastMessage = {
    tokens,
    notification: {
      title: payload.title,
      body: payload.body,
    },
    data: payload.data ?? {},
    android: { priority: "high" },
    apns: {
      payload: {
        aps: {
          sound: "default",
          badge: 1,
        },
      },
    },
  };

  try {
    const res = await admin.messaging().sendEachForMulticast(message);
    const invalid: string[] = [];
    res.responses.forEach((r, i) => {
      if (r.success) return;
      const code = r.error?.code;
      if (
        code === "messaging/registration-token-not-registered" ||
        code === "messaging/invalid-registration-token"
      ) {
        invalid.push(tokens[i]);
      }
    });
    if (invalid.length > 0) {
      await pushStore.removePushTokens(invalid);
    }
  } catch (err) {
    console.warn("[push] FCM send failed:", err);
  }
}
