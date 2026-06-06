import { Router, Request, Response, NextFunction } from "express";
import { requireAdminKey } from "../middleware/admin-auth";
import * as userStore from "../auth/user-store";
import * as feedService from "../feed/feed-service";

export const adminRouter = Router();

adminRouter.use(requireAdminKey);

adminRouter.get("/moderation/cases", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const status = req.query.status as string | undefined;
    const limit = Math.min(parseInt(String(req.query.limit || "50"), 10), 200);
    const offset = parseInt(String(req.query.offset || "0"), 10);
    const result = await feedService.listModerationCases(status, limit, offset);
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
});

adminRouter.get("/audit/events", async (req: Request, res: Response, next: NextFunction) => {
  try {
    const userId = req.query.userId as string | undefined;
    const eventType = req.query.eventType as string | undefined;
    const limit = Math.min(parseInt(String(req.query.limit || "50"), 10), 200);
    const offset = parseInt(String(req.query.offset || "0"), 10);

    const result = await userStore.listAuthEvents({ userId, eventType, limit, offset });
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
});
