import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as userStore from "../auth/user-store";
import * as storiesStore from "../stories/stories-store";

export const storiesRouter = Router();

storiesRouter.use(requireAuth);

storiesRouter.get("/", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const authors = await storiesStore.listActiveStories(userId);
    return res.json({ authors });
  } catch (err) {
    return next(err);
  }
});

storiesRouter.post("/", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { mediaUrl, mediaType } = req.body as { mediaUrl?: string; mediaType?: string };
    if (!mediaUrl?.trim()) {
      return res.status(400).json({ error: "media_url_required" });
    }
    const type = mediaType === "video" ? "video" : "image";
    const user = await userStore.getUserById(userId);
    const story = await storiesStore.createStory({
      authorId: userId,
      authorName: user?.username || user?.phone || "Member",
      authorAvatarUrl: user?.avatarUrl,
      mediaUrl: mediaUrl.trim(),
      mediaType: type,
    });
    return res.status(201).json(story);
  } catch (err) {
    return next(err);
  }
});

storiesRouter.post("/:id/view", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    await storiesStore.markStoryViewed(req.params.id, userId);
    return res.json({ ok: true });
  } catch (err) {
    return next(err);
  }
});
