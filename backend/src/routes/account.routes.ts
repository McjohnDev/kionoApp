import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as userStore from "../auth/user-store";
import * as e2eeStore from "../messaging/e2ee-store";

export const accountRouter = Router();

accountRouter.use(requireAuth);

accountRouter.get("/export", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const data = await userStore.exportUserData(userId);
    if (!data) {
      return res.status(404).json({ error: "user_not_found", message: "User not found" });
    }
    res.setHeader("Content-Disposition", 'attachment; filename="koino-account-export.json"');
    return res.status(200).json(data);
  } catch (err) {
    return next(err);
  }
});

accountRouter.post("/delete", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const { confirm } = req.body as { confirm?: boolean };
    if (confirm !== true) {
      return res.status(400).json({
        error: "bad_request",
        message: "Set confirm: true to delete your account",
      });
    }

    const deleted = await userStore.softDeleteUser(userId);
    if (!deleted) {
      return res.status(404).json({ error: "user_not_found", message: "User not found" });
    }

    await userStore.pushAuthEvent("account_deleted", { userId });
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

accountRouter.get("/e2ee-key", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const key = await e2eeStore.getPublicKey(userId);
    if (!key) return res.status(404).json({ error: "e2ee_key_not_found" });
    return res.json({ publicKeyB64: key, algorithm: "x25519-v1" });
  } catch (err) {
    return next(err);
  }
});

accountRouter.put("/e2ee-key", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const { publicKeyB64 } = req.body as { publicKeyB64?: string };
    if (!publicKeyB64) {
      return res.status(400).json({ error: "bad_request", message: "publicKeyB64 required" });
    }
    await e2eeStore.upsertPublicKey(userId, publicKeyB64);
    return res.json({ ok: true, algorithm: "x25519-v1" });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "invalid_public_key") {
      return res.status(400).json({ error: "invalid_public_key" });
    }
    return next(err);
  }
});

accountRouter.get("/security-events", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const limit = Math.min(parseInt(String(req.query.limit || "30"), 10), 100);
    const result = await userStore.listAuthEvents({ userId, limit, offset: 0 });
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
});

accountRouter.get("/blocks", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const blocks = await userStore.listBlockedUsers(userId);
    return res.status(200).json({ blocks });
  } catch (err) {
    return next(err);
  }
});

accountRouter.post("/blocks", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const { blockedUserId, reason } = req.body as { blockedUserId?: string; reason?: string };
    if (!blockedUserId) {
      return res.status(400).json({ error: "bad_request", message: "blockedUserId is required" });
    }
    if (blockedUserId === userId) {
      return res.status(400).json({ error: "bad_request", message: "You cannot block yourself" });
    }
    await userStore.blockUser(userId, blockedUserId, reason);
    await userStore.pushAuthEvent("user_blocked", {
      userId,
      metadata: { blockedUserId, reason },
    });
    return res.status(201).json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

accountRouter.delete("/blocks/:blockedUserId", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as any).userId as string;
    const { blockedUserId } = req.params;
    const removed = await userStore.unblockUser(userId, blockedUserId);
    if (!removed) {
      return res.status(404).json({ error: "not_found", message: "Block not found" });
    }
    await userStore.pushAuthEvent("user_unblocked", { userId, metadata: { blockedUserId } });
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});
