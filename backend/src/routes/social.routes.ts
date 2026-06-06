import { Router, Request, Response, NextFunction } from "express";
import * as socialStore from "../social/social-store";
import { authorDisplay } from "../routes/feed.routes";

export const socialRouter = Router();

socialRouter.get("/notifications", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const since = typeof req.query.since === "string" ? req.query.since : undefined;
    const [notifications, unreadCount] = await Promise.all([
      socialStore.listNotifications(userId, 50, since),
      socialStore.countUnreadNotifications(userId),
    ]);
    return res.json({ notifications, unreadCount });
  } catch (err) {
    return next(err);
  }
});

socialRouter.post("/notifications/:id/read", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    await socialStore.markNotificationRead(req.params.id, userId);
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

socialRouter.post("/notifications/read-all", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    await socialStore.markAllNotificationsRead(userId);
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

socialRouter.post("/friend-requests", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { toUserId } = req.body as { toUserId?: string };
    if (!toUserId) return res.status(400).json({ error: "bad_request", message: "toUserId required" });
    const { authorName } = await authorDisplay(userId);
    const request = await socialStore.sendFriendRequest(userId, toUserId, authorName);
    return res.status(201).json(request);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "cannot_request_self") {
      return res.status(400).json({ error: "cannot_request_self" });
    }
    if (message === "request_already_pending") {
      return res.status(409).json({ error: "request_already_pending" });
    }
    if (message === "already_friends") {
      return res.status(409).json({ error: "already_friends" });
    }
    return next(err);
  }
});

socialRouter.get("/friend-requests", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const requests = await socialStore.listIncomingFriendRequests(userId);
    return res.json({ requests });
  } catch (err) {
    return next(err);
  }
});

socialRouter.post("/friend-requests/:id/accept", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { authorName } = await authorDisplay(userId);
    const updated = await socialStore.respondFriendRequest(req.params.id, userId, true, authorName);
    return res.json(updated);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "request_not_found") return res.status(404).json({ error: "request_not_found" });
    if (message === "forbidden") return res.status(403).json({ error: "forbidden" });
    return next(err);
  }
});

socialRouter.post("/follow/:userId", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const targetId = req.params.userId;
    if (!targetId) return res.status(400).json({ error: "bad_request", message: "userId required" });
    await socialStore.followUser(userId, targetId);
    return res.status(201).json({ ok: true, following: true });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "cannot_follow_self") {
      return res.status(400).json({ error: "cannot_follow_self" });
    }
    return next(err);
  }
});

socialRouter.delete("/follow/:userId", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    await socialStore.unfollowUser(userId, req.params.userId);
    return res.json({ ok: true, following: false });
  } catch (err) {
    return next(err);
  }
});

socialRouter.get("/following", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const users = await socialStore.listFollowingUsers(userId);
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

socialRouter.get("/followers", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const users = await socialStore.listFollowerUsers(userId);
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

socialRouter.get("/follow/:userId/status", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const following = await socialStore.isFollowing(userId, req.params.userId);
    return res.json({ following });
  } catch (err) {
    return next(err);
  }
});

socialRouter.post("/friend-requests/:id/decline", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { authorName } = await authorDisplay(userId);
    const updated = await socialStore.respondFriendRequest(req.params.id, userId, false, authorName);
    return res.json(updated);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "request_not_found") return res.status(404).json({ error: "request_not_found" });
    if (message === "forbidden") return res.status(403).json({ error: "forbidden" });
    return next(err);
  }
});
