import { Router, Request, Response, NextFunction } from "express";
import * as userStore from "../auth/user-store";
import { requireAuth } from "../middleware/auth";
import * as feedService from "../feed/feed-service";
import { ReactionType, VALID_REACTIONS } from "../feed/feed-types";

export const feedRouter = Router();

type PostType = "text" | "scripture" | "prayer_request" | "testimony";

export async function authorDisplay(userId: string): Promise<{ authorName: string; authorAvatarUrl?: string }> {
  const user = await userStore.getUserById(userId);
  return {
    authorName: user?.username || user?.phone || "Member",
    authorAvatarUrl: user?.avatarUrl,
  };
}

function parseListQuery(req: Request) {
  const userId = (req as Request & { userId?: string }).userId;
  const feedRaw = req.query.feed as string | undefined;
  const feed =
    feedRaw === "following" ? "following" : feedRaw === "groups" ? "groups" : "all";
  const modeRaw = req.query.mode as string | undefined;
  const mode = modeRaw === "ranked" ? "ranked" : "chronological";
  return {
    limit: Math.min(parseInt((req.query.limit as string) || "50", 10), 100),
    type: req.query.type as PostType | undefined,
    search: req.query.search as string | undefined,
    offset: parseInt((req.query.offset as string) || "0", 10),
    viewerId: userId,
    feed: feed as "all" | "following" | "groups",
    groupId: req.query.groupId as string | undefined,
    mode: mode as "chronological" | "ranked",
  };
}

async function handleList(req: Request, res: Response, next: NextFunction) {
  try {
    const { limit, type, search, offset, viewerId, feed, groupId, mode } = parseListQuery(req);
    const posts = await feedService.listPosts(
      limit,
      type,
      search,
      offset,
      viewerId,
      mode,
      feed,
      groupId,
    );
    return res.json({ posts });
  } catch (err) {
    return next(err);
  }
}

// Canonical v1: GET /api/v1/posts/feed
feedRouter.get("/feed", requireAuth, handleList);

// Legacy: GET /posts/posts (when mounted at /posts)
feedRouter.get("/posts", requireAuth, handleList);

feedRouter.get("/me/posts", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const posts = await feedService.getUserPosts(userId);
    return res.json({ posts });
  } catch (err) {
    return next(err);
  }
});

feedRouter.get("/posts/:id", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId;
    const post = await feedService.getPost(req.params.id, userId);
    if (!post) return res.status(404).json({ error: "post_not_found" });
    const { comments } = await feedService.listComments(post.id, { limit: 20, viewerId: userId });
    return res.json({ post, comments });
  } catch (err) {
    return next(err);
  }
});

feedRouter.get("/:id", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId;
    const post = await feedService.getPost(req.params.id, userId);
    if (!post) return res.status(404).json({ error: "post_not_found" });
    const { comments } = await feedService.listComments(post.id, { limit: 20, viewerId: userId });
    return res.json({ post, comments });
  } catch (err) {
    return next(err);
  }
});

async function handleCreate(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { content, postType, imageUrl, visibility, scriptureRef, groupId } = req.body as {
      content?: string;
      postType?: PostType;
      imageUrl?: string;
      visibility?: "public" | "friends" | "private";
      scriptureRef?: string;
      groupId?: string;
    };
    const { authorName, authorAvatarUrl } = await authorDisplay(userId);
    const post = await feedService.createPost(
      userId,
      authorName,
      content || "",
      postType || "text",
      imageUrl,
      visibility || "public",
      authorAvatarUrl,
      scriptureRef,
      groupId,
    );
    return res.status(201).json(post);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "not_group_member") {
      return res.status(403).json({ error: "not_group_member" });
    }
    if (message === "post_content_empty") {
      return res.status(400).json({ error: "post_content_empty", message: "Post content cannot be empty" });
    }
    if (message === "post_too_long") {
      return res.status(400).json({ error: "post_too_long" });
    }
    return next(err);
  }
}

feedRouter.post("/", requireAuth, handleCreate);
feedRouter.post("/posts", requireAuth, handleCreate);

async function handleReact(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { reactionType } = req.body as { reactionType?: string };
    const type = (reactionType || "amen") as ReactionType;
    if (!VALID_REACTIONS.includes(type)) {
      return res.status(400).json({ error: "invalid_reaction" });
    }
    const { authorName } = await authorDisplay(userId);
    const post = await feedService.reactToPost(req.params.id, userId, type, authorName);
    return res.json(post);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    return next(err);
  }
}

feedRouter.post("/:id/react", requireAuth, handleReact);
feedRouter.post("/posts/:id/react", requireAuth, handleReact);

feedRouter.post("/:id/like", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const post = await feedService.likePost(req.params.id, userId);
    return res.json(post);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    return next(err);
  }
});

feedRouter.post("/posts/:id/like", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const post = await feedService.likePost(req.params.id, userId);
    return res.json(post);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    return next(err);
  }
});

async function handleJoinPrayer(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { authorName } = await authorDisplay(userId);
    const post = await feedService.joinPrayer(req.params.id, userId, authorName);
    return res.json(post);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    return next(err);
  }
}

feedRouter.post("/:id/join-prayer", requireAuth, handleJoinPrayer);
feedRouter.post("/posts/:id/join-prayer", requireAuth, handleJoinPrayer);

async function handleAddComment(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { content, parentId } = req.body as { content?: string; parentId?: string };
    const { authorName } = await authorDisplay(userId);
    const comment = await feedService.addComment(
      req.params.id,
      userId,
      authorName,
      content || "",
      parentId,
    );
    return res.status(201).json(comment);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    if (message === "parent_comment_not_found") {
      return res.status(400).json({ error: "parent_comment_not_found" });
    }
    if (message === "comment_content_empty") return res.status(400).json({ error: "comment_content_empty" });
    if (message === "comment_too_long") return res.status(400).json({ error: "comment_too_long" });
    return next(err);
  }
}

feedRouter.post("/:id/comments", requireAuth, handleAddComment);
feedRouter.post("/posts/:id/comments", requireAuth, handleAddComment);

async function handleListComments(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId;
    const offset = parseInt((req.query.offset as string) || "0", 10);
    const limit = Math.min(parseInt((req.query.limit as string) || "20", 10), 100);
    const result = await feedService.listComments(req.params.id, { offset, limit, viewerId: userId });
    return res.json(result);
  } catch (err) {
    return next(err);
  }
}

feedRouter.get("/:id/comments", requireAuth, handleListComments);
feedRouter.get("/posts/:id/comments", requireAuth, handleListComments);

async function handleLikeComment(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const result = await feedService.likeComment(req.params.commentId, userId);
    return res.json(result);
  } catch (err) {
    return next(err);
  }
}

feedRouter.post("/comments/:commentId/like", requireAuth, handleLikeComment);

async function handleReport(req: Request, res: Response, next: NextFunction) {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { reason, details } = req.body as { reason?: string; details?: string };
    const result = await feedService.reportPost(req.params.id, userId, reason || "other", details);
    return res.json(result);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "post_not_found") return res.status(404).json({ error: "post_not_found" });
    return next(err);
  }
}

feedRouter.post("/:id/report", requireAuth, handleReport);
feedRouter.post("/posts/:id/report", requireAuth, handleReport);
