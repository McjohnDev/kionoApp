import dotenv from "dotenv";

dotenv.config();

export const config = {
  port: parseInt(process.env.PORT || "4000", 10),
  jwtSecret: process.env.JWT_SECRET || "local-dev-secret-change-me",
  isDevelopment: process.env.NODE_ENV !== "production",
  isTest: process.env.NODE_ENV === "test",
  databaseUrl: process.env.DATABASE_URL || "",
  redisUrl: process.env.REDIS_URL || "",
  authStore: process.env.AUTH_STORE || (process.env.DATABASE_URL ? "postgres" : "memory"),
  otpTtlSeconds: parseInt(process.env.OTP_TTL_SECONDS || "300", 10),
  otpResendMaxPerHour: parseInt(process.env.OTP_RESEND_MAX_PER_HOUR || "3", 10),
  maxDevicesPerUser: parseInt(process.env.MAX_DEVICES_PER_USER || "5", 10),
  authRateLimitWindowMs: parseInt(process.env.AUTH_RATE_LIMIT_WINDOW_MS || "900000", 10),
  authRateLimitMax: parseInt(process.env.AUTH_RATE_LIMIT_MAX || "100", 10),
  otpStartRateLimitMax: parseInt(process.env.OTP_START_RATE_LIMIT_MAX || "20", 10),
  forceHttps: process.env.FORCE_HTTPS === "1",
  tlsKeyPath: process.env.TLS_KEY_PATH || "",
  tlsCertPath: process.env.TLS_CERT_PATH || "",
  twoFaIssuer: process.env.TWO_FA_ISSUER || "KoinoApp",
  adminApiKey: process.env.ADMIN_API_KEY || "",
};

if (config.jwtSecret === "local-dev-secret-change-me" && !config.isDevelopment && !config.isTest) {
  console.warn("[config] Using default JWT_SECRET in non-development environment!");
}
