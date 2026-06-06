import { Request, Response, NextFunction } from "express";
import { config } from "../config";

/** GAP-12: Admin audit access via X-Admin-Key header */
export function requireAdminKey(req: Request, res: Response, next: NextFunction) {
  const key = req.headers["x-admin-key"];
  if (!config.adminApiKey) {
    return res.status(503).json({
      error: "admin_not_configured",
      message: "Admin API key is not configured on this server",
    });
  }
  if (key !== config.adminApiKey) {
    return res.status(401).json({ error: "unauthorized", message: "Invalid admin key" });
  }
  return next();
}
