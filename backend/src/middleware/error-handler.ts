import { Request, Response, NextFunction } from "express";

export interface ApiError extends Error {
  statusCode?: number;
  code?: string;
}

/**
 * Maps known error strings thrown by auth-service to HTTP responses.
 * This keeps the service layer clean and framework-agnostic.
 */
const ERROR_MAP: Record<string, { status: number; code: string; message: string }> = {
  // Registration / OTP
  challenge_invalid: { status: 400, code: "challenge_invalid", message: "Challenge is invalid or expired" },
  challenge_locked: { status: 429, code: "challenge_locked", message: "Too many attempts. Try again later." },
  otp_invalid: { status: 400, code: "otp_invalid", message: "Invalid verification code" },
  resend_cooldown: { status: 429, code: "resend_cooldown", message: "Please wait before requesting a new code" },
  age_not_attested: {
    status: 403,
    code: "age_not_attested",
    message: "Age confirmation (13+) is required to create an account",
  },
  guidelines_not_accepted: {
    status: 403,
    code: "guidelines_not_accepted",
    message: "Community guidelines acceptance is required to create an account",
  },
  resend_rate_limit: {
    status: 429,
    code: "resend_rate_limit",
    message: "Too many code requests. Please try again later.",
  },
  invalid_phone: {
    status: 400,
    code: "invalid_phone",
    message: "Phone number must be valid E.164 format (e.g. +237612345678)",
  },
  two_fa_required: {
    status: 403,
    code: "two_fa_required",
    message: "Two-factor authentication code is required",
  },
  two_fa_invalid: {
    status: 401,
    code: "two_fa_invalid",
    message: "Invalid two-factor authentication code",
  },
  two_fa_not_setup: {
    status: 400,
    code: "two_fa_not_setup",
    message: "Two-factor authentication is not set up",
  },
  two_fa_not_enabled: {
    status: 400,
    code: "two_fa_not_enabled",
    message: "Two-factor authentication is not enabled",
  },
  user_exists: { status: 409, code: "user_exists", message: "An account with this email already exists" },
  phone_already_registered: {
    status: 409,
    code: "phone_already_registered",
    message: "This phone number already has an account. Please sign in instead.",
  },
  phone_not_registered: {
    status: 404,
    code: "phone_not_registered",
    message: "No account found for this number. Please create an account first.",
  },
  gender_required: {
    status: 400,
    code: "gender_required",
    message: "Please select Brother or Sister (gender) to complete your profile.",
  },

  // Auth
  invalid_credentials: { status: 401, code: "invalid_credentials", message: "Invalid email or password" },
  refresh_invalid: { status: 401, code: "refresh_invalid", message: "Invalid or expired refresh token" },
  user_not_found: { status: 404, code: "user_not_found", message: "User not found" },

  // Generic fallbacks
  unauthorized: { status: 401, code: "unauthorized", message: "Unauthorized" },
};

export function errorHandler(err: unknown, _req: Request, res: Response, _next: NextFunction) {
  console.error("[error]", err);

  if (err instanceof Error) {
    const known = ERROR_MAP[err.message];
    if (known) {
      return res.status(known.status).json({
        error: known.code,
        message: known.message,
      });
    }

    // JWT errors from jsonwebtoken
    if (err.name === "JsonWebTokenError" || err.name === "TokenExpiredError") {
      return res.status(401).json({
        error: "unauthorized",
        message: "Invalid or expired token",
      });
    }
  }

  // Unknown / unexpected errors
  return res.status(500).json({
    error: "internal_error",
    message: "An unexpected error occurred",
  });
}
