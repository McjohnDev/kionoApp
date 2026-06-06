import Redis from "ioredis";
import { config } from "../config";

let client: Redis | null = null;
let redisUnavailable = false;

export function getRedis(): Redis | null {
  if (!config.redisUrl || redisUnavailable) return null;
  if (!client) {
    client = new Redis(config.redisUrl, {
      maxRetriesPerRequest: 1,
      retryStrategy: () => null,
      lazyConnect: true,
      enableOfflineQueue: false,
    });
    client.on("error", () => {
      // Avoid console spam when Redis is not running locally.
    });
  }
  return client;
}

export async function ensureRedisConnected(): Promise<Redis | null> {
  const redis = getRedis();
  if (!redis) return null;
  try {
    if (redis.status !== "ready") {
      await redis.connect();
    }
    await redis.ping();
    return redis;
  } catch {
    redisUnavailable = true;
    try {
      await redis.quit();
    } catch {
      /* ignore */
    }
    client = null;
    if (config.isDevelopment) {
      console.warn("[redis] unavailable — using postgres for OTP cache");
    }
    return null;
  }
}

export async function closeRedis(): Promise<void> {
  if (client) {
    try {
      await client.quit();
    } catch {
      /* ignore */
    }
    client = null;
  }
  redisUnavailable = false;
}
