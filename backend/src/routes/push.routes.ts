import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as pushStore from "../push/push-store";

export const pushRouter = Router();

pushRouter.use(requireAuth);

pushRouter.post("/register-token", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const { token, platform } = req.body as { token?: string; platform?: string };
    if (!token?.trim()) {
      return res.status(400).json({ error: "push_token_empty", message: "token is required" });
    }
    const plat =
      platform === "ios" ? "ios" : platform === "web" ? "web" : "android";
    await pushStore.upsertPushToken(userId, plat, token.trim());
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

pushRouter.get("/tokens", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const tokens = await pushStore.listPushTokensForUser(userId);
    return res.json({ tokens });
  } catch (err) {
    return next(err);
  }
});
