import express from "express";
import cors from "cors";
import path from "path";
import fs from "fs";
import multer from "multer";
import { authRouter } from "./routes/auth.routes";
import { profileRouter } from "./routes/profile.routes";
import { feedRouter } from "./routes/feed.routes";
import { accountRouter } from "./routes/account.routes";
import { adminRouter } from "./routes/admin.routes";
import { messagingRouter } from "./routes/messaging.routes";
import { usersRouter } from "./routes/users.routes";
import { socialRouter } from "./routes/social.routes";
import { storiesRouter } from "./routes/stories.routes";
import { groupsRouter } from "./routes/groups.routes";
import { pushRouter } from "./routes/push.routes";
import { errorHandler } from "./middleware/error-handler";
import { requireAuth } from "./middleware/auth";
import { authRateLimiter } from "./middleware/rate-limit";
import { securityHeaders, forceHttpsRedirect } from "./middleware/security";
import { devApiLogMiddleware } from "./debug/dev-api-log";

export function createApp() {
  const app = express();

  app.set("trust proxy", 1);
  app.use(securityHeaders());
  app.use(forceHttpsRedirect);

  const allowedOrigins = [
    "http://localhost",
    "http://127.0.0.1",
    "http://10.0.2.2",
    /^http:\/\/localhost:\d+$/,
    /^http:\/\/127\.0\.0\.1:\d+$/,
    /^http:\/\/10\.0\.2\.2:\d+$/,
  ];

  app.use(
    cors({
      origin: (origin, callback) => {
        if (!origin) return callback(null, true);
        const isAllowed = allowedOrigins.some((o) =>
          typeof o === "string" ? origin === o : o.test(origin),
        );
        callback(null, isAllowed);
      },
      credentials: true,
    }),
  );

  app.use(express.json({ limit: "1mb" }));

  const uploadsDir = path.resolve(process.cwd(), "uploads");
  if (!fs.existsSync(uploadsDir)) {
    fs.mkdirSync(uploadsDir, { recursive: true });
  }
  app.use("/uploads", express.static(uploadsDir));

  const upload = multer({
    storage: multer.diskStorage({
      destination: (_req, _file, cb) => cb(null, uploadsDir),
      filename: (_req, file, cb) => {
        const ext = path.extname(file.originalname || ".dat").toLowerCase();
        cb(null, `${Date.now()}-${Math.random().toString(36).slice(2)}${ext}`);
      },
    }),
    limits: { fileSize: 15 * 1024 * 1024 },
    fileFilter: (_req, file, cb) => {
      const ok = /image|video/i.test(file.mimetype || "");
      if (!ok) return cb(new Error("only images and videos allowed"));
      cb(null, true);
    },
  });

  app.post("/upload", requireAuth, upload.single("file"), (req, res) => {
    if (!req.file) {
      return res.status(400).json({ error: "no_file", message: "No file uploaded" });
    }
    const url = `/uploads/${req.file.filename}`;
    return res.json({ url, size: req.file.size, mime: req.file.mimetype });
  });

  app.use(devApiLogMiddleware);

  app.get(["/", "/health"], (_req, res) => {
    res.json({
      status: "ok",
      service: "koino-backend",
      apiVersion: "v1",
      time: new Date().toISOString(),
    });
  });

  app.get("/api/openapi/v1-auth-phone.yaml", (_req, res) => {
    res.sendFile(path.resolve(process.cwd(), "..", "api", "openapi", "v1-auth-phone.yaml"));
  });

  app.use("/api/v1/auth", authRateLimiter, authRouter);
  app.use("/auth", authRateLimiter, authRouter);

  app.use("/api/v1/account", accountRouter);
  app.use("/api/v1/admin", adminRouter);
  app.use("/profile", profileRouter);
  app.use("/api/v1/posts", feedRouter);
  app.use("/api/v1/conversations", messagingRouter);
  app.use("/api/v1/users", usersRouter);
  app.use("/api/v1/social", requireAuth, socialRouter);
  app.use("/api/v1/stories", storiesRouter);
  app.use("/api/v1/groups", groupsRouter);
  app.use("/api/v1/push", pushRouter);
  app.use("/posts", feedRouter); // legacy paths (/posts/posts, etc.)

  app.get("/me", (req, res, next) => {
    req.url = "/me";
    profileRouter(req, res, next);
  });

  app.use(errorHandler);
  return app;
}
