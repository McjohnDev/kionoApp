import { Router, Request, Response, NextFunction } from "express";
import { requireAuth } from "../middleware/auth";
import * as messagingStore from "../messaging/messaging-store";
import * as userStore from "../auth/user-store";

export const messagingRouter = Router();

messagingRouter.get("/", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const conversations = await messagingStore.listConversations(userId);
    return res.json({ conversations });
  } catch (err) {
    return next(err);
  }
});

messagingRouter.post("/", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const { participantUserId, type, title, memberIds } = req.body as {
      participantUserId?: string;
      type?: string;
      title?: string;
      memberIds?: string[];
    };

    if (type === "group" && memberIds && memberIds.length > 0) {
      return res.status(501).json({ error: "group_not_implemented" });
    }

    if (!participantUserId) {
      return res.status(400).json({ error: "participant_required" });
    }

    const conversation = await messagingStore.createDirectConversation(userId, participantUserId);
    const other = await userStore.getUserById(participantUserId);
    return res.status(201).json({
      ...conversation,
      title: other?.username || other?.phone || conversation.title,
    });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "user_not_found") return res.status(404).json({ error: "user_not_found" });
    if (message === "cannot_message_self") return res.status(400).json({ error: "cannot_message_self" });
    return next(err);
  }
});

messagingRouter.get("/:id/messages", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const limit = Math.min(parseInt(String(req.query.limit || "50"), 10), 100);
    const messages = await messagingStore.listMessages(req.params.id, userId, limit);
    return res.json({ messages });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "conversation_not_found") return res.status(404).json({ error: "conversation_not_found" });
    return next(err);
  }
});

messagingRouter.post("/:id/messages", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as Request & { userId: string }).userId;
    const { content, ciphertextB64, nonceB64, isE2ee } = req.body as {
      content?: string;
      ciphertextB64?: string;
      nonceB64?: string;
      isE2ee?: boolean;
    };
    const message = await messagingStore.sendMessage(req.params.id, userId, {
      content,
      ciphertextB64,
      nonceB64,
      isE2ee,
    });
    return res.status(201).json(message);
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : "";
    if (message === "conversation_not_found") return res.status(404).json({ error: "conversation_not_found" });
    if (message === "message_empty") return res.status(400).json({ error: "message_empty" });
    return next(err);
  }
});
