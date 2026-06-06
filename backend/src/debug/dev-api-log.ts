import fs from "fs";
import path from "path";
import { Request, Response, NextFunction } from "express";
import { config } from "../config";

const LOG_FILE = path.join(process.cwd(), "dev-api.log");

/** Dev-only: log every API request to console + dev-api.log (OTP still in dev-otp.log). */
export function devApiLogMiddleware(req: Request, res: Response, next: NextFunction): void {
  if (!config.isDevelopment || config.isTest) {
    next();
    return;
  }

  const started = Date.now();
  const ip = req.socket.remoteAddress ?? req.ip ?? "?";

  res.on("finish", () => {
    const ms = Date.now() - started;
    const line = `${new Date().toISOString()} ${req.method} ${req.originalUrl} ${res.statusCode} ${ms}ms ip=${ip}`;
    console.log(`[api] ${line}`);
    try {
      fs.appendFileSync(LOG_FILE, `${line}\n`, "utf8");
    } catch {
      /* ignore disk errors in dev */
    }
  });

  next();
}
