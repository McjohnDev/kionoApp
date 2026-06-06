import { Router, Request, Response, NextFunction } from "express";
import {
  registerResend,
  phoneStart,
  phoneVerify,
  refresh,
  logout,
  logoutAll,
  cancelChallenge,
} from "../auth/auth-service";
import * as twoFa from "../auth/two-fa-service";
import jwt from "jsonwebtoken";
import { config } from "../config";
import { otpStartRateLimiter } from "../middleware/rate-limit";

export const authRouter = Router();

function requireAuth(req: Request, res: Response, next: NextFunction) {
  const authHeader = req.headers.authorization;
  if (!authHeader?.startsWith("Bearer ")) {
    return res.status(401).json({ error: "unauthorized", message: "Missing Bearer token" });
  }

  const token = authHeader.slice(7);
  try {
    const payload = jwt.verify(token, config.jwtSecret) as { sub: string; sid: string };
    (req as any).user = { id: payload.sub, sessionId: payload.sid };
    (req as any).userId = payload.sub;
    return next();
  } catch {
    return res.status(401).json({ error: "unauthorized", message: "Invalid or expired token" });
  }
}

async function handleRegisterPhone(req: Request, res: Response, next: NextFunction) {
  try {
    const { phone, ageAttested, guidelinesAccepted } = req.body as {
      phone?: string;
      ageAttested?: boolean;
      guidelinesAccepted?: boolean;
    };
    if (!phone) {
      return res.status(400).json({ error: "bad_request", message: "phone is required" });
    }
    const result = await phoneStart(phone, {
      ageAttested: ageAttested === true,
      guidelinesAccepted: guidelinesAccepted === true,
    });
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
}

async function handleVerifyPhone(req: Request, res: Response, next: NextFunction) {
  try {
    const { challengeId, otpCode, deviceName, ageAttested, guidelinesAccepted, totpCode } =
      req.body as {
        challengeId?: string;
        otpCode?: string;
        deviceName?: string;
        ageAttested?: boolean;
        guidelinesAccepted?: boolean;
        totpCode?: string;
      };
    if (!challengeId || !otpCode || !deviceName) {
      return res.status(400).json({
        error: "bad_request",
        message: "challengeId, otpCode and deviceName are required",
      });
    }
    const result = await phoneVerify(challengeId, otpCode, deviceName, {
      ageAttested: ageAttested === true,
      guidelinesAccepted: guidelinesAccepted === true,
      totpCode,
    });
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
}

async function handleResendOtp(req: Request, res: Response, next: NextFunction) {
  try {
    const { challengeId } = req.body;
    if (!challengeId) {
      return res.status(400).json({ error: "bad_request", message: "challengeId is required" });
    }
    await registerResend(challengeId);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return next(err);
  }
}

async function handleRefreshToken(req: Request, res: Response, next: NextFunction) {
  try {
    const { refreshToken, deviceName } = req.body;
    if (!refreshToken || !deviceName) {
      return res.status(400).json({
        error: "bad_request",
        message: "refreshToken and deviceName are required",
      });
    }
    const result = await refresh(refreshToken, deviceName);
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
}

authRouter.post("/cancel-challenge", async (req, res, next) => {
  try {
    const { challengeId } = req.body as { challengeId?: string };
    if (!challengeId) {
      return res.status(400).json({ error: "bad_request", message: "challengeId is required" });
    }
    await cancelChallenge(challengeId);
    return res.status(200).json({ ok: true });
  } catch (err) {
    return next(err);
  }
});

authRouter.post("/register-phone", otpStartRateLimiter, handleRegisterPhone);
authRouter.post("/verify-phone", handleVerifyPhone);
authRouter.post("/resend-otp", handleResendOtp);
authRouter.post("/refresh-token", handleRefreshToken);

authRouter.post("/phone/start", otpStartRateLimiter, handleRegisterPhone);
authRouter.post("/phone/verify", handleVerifyPhone);
authRouter.post("/register/resend", handleResendOtp);
authRouter.post("/refresh", handleRefreshToken);

authRouter.post("/2fa/setup", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const result = await twoFa.setupTwoFa(userId);
    return res.status(200).json(result);
  } catch (err) {
    return next(err);
  }
});

authRouter.post("/2fa/verify", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const { totpCode } = req.body as { totpCode?: string };
    if (!totpCode) {
      return res.status(400).json({ error: "bad_request", message: "totpCode is required" });
    }
    await twoFa.verifyAndEnableTwoFa(userId, totpCode);
    return res.status(200).json({ ok: true, enabled: true });
  } catch (err) {
    return next(err);
  }
});

authRouter.post("/2fa/disable", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const { totpCode } = req.body as { totpCode?: string };
    if (!totpCode) {
      return res.status(400).json({ error: "bad_request", message: "totpCode is required" });
    }
    await twoFa.disableTwoFa(userId, totpCode);
    return res.status(200).json({ ok: true, enabled: false });
  } catch (err) {
    return next(err);
  }
});

authRouter.get("/2fa/status", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).userId as string;
    const status = await twoFa.getTwoFaStatus(userId);
    return res.status(200).json(status);
  } catch (err) {
    return next(err);
  }
});

authRouter.post("/logout", requireAuth, async (req, res, next) => {
  try {
    const sessionId = (req as any).user?.sessionId;
    if (sessionId) await logout(sessionId);
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});

authRouter.post("/logout-all", requireAuth, async (req, res, next) => {
  try {
    const userId = (req as any).user?.id;
    if (userId) await logoutAll(userId);
    return res.status(204).send();
  } catch (err) {
    return next(err);
  }
});
