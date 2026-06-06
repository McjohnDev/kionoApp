import helmet from "helmet";
import { Request, Response, NextFunction } from "express";
import { config } from "../config";

/** GAP-13: Security headers (TLS termination typically at reverse proxy in prod) */
export function securityHeaders() {
  return helmet({
    contentSecurityPolicy: config.isDevelopment ? false : undefined,
    hsts: config.forceHttps ? { maxAge: 31536000, includeSubDomains: true } : false,
  });
}

/** Redirect HTTP → HTTPS when FORCE_HTTPS=1 (behind TLS-terminating proxy) */
export function forceHttpsRedirect(req: Request, res: Response, next: NextFunction) {
  if (!config.forceHttps) return next();
  const proto = req.headers["x-forwarded-proto"];
  if (proto && proto !== "https") {
    return res.redirect(301, `https://${req.headers.host}${req.url}`);
  }
  return next();
}
