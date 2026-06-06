import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as groupsStore from "../groups/groups-store";
import * as userStore from "../auth/user-store";

export const groupsRouter = Router();

groupsRouter.use(requireAuth);

groupsRouter.get("/", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const result = await groupsStore.listGroupsForUser(userId);
    return res.json(result);
  } catch (err) {
    return next(err);
  }
});

groupsRouter.post("/", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { name, description, visibility } = req.body as {
      name?: string;
      description?: string;
      visibility?: string;
    };
    const vis = visibility === "private" ? "private" : "public";
    const group = await groupsStore.createGroup(userId, name || "", description, vis);
    return res.status(201).json(group);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "group_name_empty") {
      return res.status(400).json({ error: "group_name_empty" });
    }
    return next(err);
  }
});

groupsRouter.get("/:id", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId;
    const group = await groupsStore.getGroup(req.params.id, userId);
    if (!group) return res.status(404).json({ error: "group_not_found" });
    return res.json(group);
  } catch (err) {
    return next(err);
  }
});

groupsRouter.post("/join-by-code", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { code } = req.body as { code?: string };
    if (!code?.trim()) {
      return res.status(400).json({ error: "invite_code_invalid", message: "Invite code is required" });
    }
    const user = await userStore.getUserById(userId);
    const joinerName = user?.username || user?.phone || "Member";
    const group = await groupsStore.joinGroupByInviteCode(code, userId, joinerName);
    return res.json(group);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "invite_code_invalid") {
      return res.status(404).json({ error: "invite_code_invalid", message: "Invalid or expired invite code" });
    }
    return next(err);
  }
});

groupsRouter.post("/:id/regenerate-invite", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const group = await groupsStore.regenerateGroupInviteCode(req.params.id, userId);
    return res.json(group);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "group_not_found") return res.status(404).json({ error: "group_not_found" });
    if (message === "group_not_private") return res.status(400).json({ error: "group_not_private" });
    if (message === "forbidden") return res.status(403).json({ error: "forbidden" });
    return next(err);
  }
});

groupsRouter.post("/:id/join", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    const { inviteCode } = req.body as { inviteCode?: string };
    const user = await userStore.getUserById(userId);
    const joinerName = user?.username || user?.phone || "Member";
    const group = await groupsStore.joinGroup(req.params.id, userId, joinerName, inviteCode);
    return res.json(group);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "group_not_found") return res.status(404).json({ error: "group_not_found" });
    if (message === "group_private") {
      return res.status(403).json({
        error: "group_private",
        message: "This is a private group — enter a valid invite code to join.",
      });
    }
    return next(err);
  }
});

groupsRouter.delete("/:id/leave", async (req, res, next) => {
  try {
    const userId = (req as Request & { userId?: string }).userId as string;
    await groupsStore.leaveGroup(req.params.id, userId);
    return res.json({ ok: true });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "owner_cannot_leave_alone") {
      return res.status(400).json({ error: "owner_cannot_leave_alone" });
    }
    return next(err);
  }
});
