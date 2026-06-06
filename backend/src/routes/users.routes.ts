import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as userStore from "../auth/user-store";
import * as e2eeStore from "../messaging/e2ee-store";
import * as socialStore from "../social/social-store";
import * as feedService from "../feed/feed-service";

export const usersRouter = Router();

usersRouter.use(requireAuth);

usersRouter.get("/directory", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const limit = Math.min(parseInt(String(req.query.limit || "30"), 10), 100);
    const users = await userStore.listDirectoryUsers(userId, limit);
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/:userId/posts", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const viewerId = (req as Request & { userId: string }).userId;
    const { userId } = req.params;
    const user = await userStore.getUserById(userId);
    if (!user) return res.status(404).json({ error: "user_not_found" });
    const posts = await feedService.getUserPostsForViewer(userId, viewerId);
    return res.json({ posts });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/:userId/profile", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const viewerId = (req as Request & { userId: string }).userId;
    const { userId } = req.params;
    const user = await userStore.getUserById(userId);
    if (!user) return res.status(404).json({ error: "user_not_found" });

    const [followerCount, followingCount, isFollowing] = await Promise.all([
      socialStore.countFollowers(userId),
      socialStore.countFollowing(userId),
      viewerId !== userId ? socialStore.isFollowing(viewerId, userId) : false,
    ]);

    return res.json({
      id: user.id,
      username: user.username,
      avatarUrl: user.avatarUrl,
      bio: user.bio,
      gender: user.gender ?? null,
      onboardingCompleted: !!user.onboardingCompletedAt,
      followerCount,
      followingCount,
      isFollowing,
      isSelf: viewerId === userId,
    });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/by-username/:username", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const user = await userStore.getUserByUsername(req.params.username);
    if (!user) return res.status(404).json({ error: "user_not_found" });
    return res.json({
      id: user.id,
      username: user.username,
      avatarUrl: user.avatarUrl,
      gender: user.gender ?? null,
      onboardingCompleted: !!user.onboardingCompletedAt,
    });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/:userId/followers", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { userId } = req.params;
    const user = await userStore.getUserById(userId);
    if (!user) return res.status(404).json({ error: "user_not_found" });
    const users = await socialStore.listFollowerUsers(userId);
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/:userId/following", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const { userId } = req.params;
    const user = await userStore.getUserById(userId);
    if (!user) return res.status(404).json({ error: "user_not_found" });
    const users = await socialStore.listFollowingUsers(userId);
    return res.json({ users });
  } catch (err) {
    return next(err);
  }
});

usersRouter.get("/:userId/e2ee-key", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const key = await e2eeStore.getPublicKey(req.params.userId);
    if (!key) return res.status(404).json({ error: "e2ee_key_not_found" });
    return res.json({ userId: req.params.userId, publicKeyB64: key, algorithm: "x25519-v1" });
  } catch (err) {
    return next(err);
  }
});
