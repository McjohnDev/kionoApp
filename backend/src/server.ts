import fs from "fs";
import http from "http";
import https from "https";
import { createApp } from "./app";
import { config } from "./config";
import { getPool } from "./db/pool";
import { ensureRedisConnected } from "./db/redis";
import { attachMessagingRealtime } from "./messaging/messaging-realtime";
import { isFcmConfigured } from "./push/fcm-service";

const app = createApp();

function startServer() {
  const storeMode = getPool() ? "postgres" : "memory";

  const onListen = (redisMode: string) => {
    console.log(`\n🚀 KoinoApp backend running on port ${config.port}`);
    console.log(`   Auth store: ${storeMode} | OTP cache: ${redisMode}`);
    console.log(`   Max devices/user: ${config.maxDevicesPerUser}`);
    console.log(`   Health: http://localhost:${config.port}/health`);
    console.log(`   Auth (v1): http://localhost:${config.port}/api/v1/auth/register-phone`);
    console.log(`   Realtime: Socket.io on /socket.io`);
    console.log(`   Push (FCM): ${isFcmConfigured() ? "enabled" : "disabled (set FIREBASE_SERVICE_ACCOUNT_PATH)"}\n`);
  };

  const listen = async (server: http.Server | https.Server) => {
    attachMessagingRealtime(server);
    const redis = await ensureRedisConnected();
    const redisMode = redis ? "redis" : "postgres-or-memory";
    server.listen(config.port, "0.0.0.0", () => onListen(redisMode));
  };

  if (config.tlsKeyPath && config.tlsCertPath && fs.existsSync(config.tlsKeyPath) && fs.existsSync(config.tlsCertPath)) {
    const options = {
      key: fs.readFileSync(config.tlsKeyPath),
      cert: fs.readFileSync(config.tlsCertPath),
    };
    listen(https.createServer(options, app));
    console.log("   TLS: enabled (direct HTTPS)");
  } else {
    listen(http.createServer(app));
  }
}

if (require.main === module) {
  startServer();
  process.on("SIGINT", () => process.exit(0));
}

export default app;
