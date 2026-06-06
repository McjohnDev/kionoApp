import rateLimit from "express-rate-limit";
import { config } from "../config";

/** GAP-13: Gateway-style rate limits on auth endpoints */
export const authRateLimiter = rateLimit({
  windowMs: config.authRateLimitWindowMs,
  max: config.isTest ? 10_000 : config.authRateLimitMax,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    error: "rate_limit_exceeded",
    message: "Too many requests. Please try again later.",
  },
});

export const otpStartRateLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: config.isTest ? 10_000 : config.otpStartRateLimitMax,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    error: "rate_limit_exceeded",
    message: "Too many OTP requests from this IP. Try again later.",
  },
});
