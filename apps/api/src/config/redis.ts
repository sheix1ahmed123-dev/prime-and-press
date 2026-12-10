import { Redis } from "ioredis";
import { env } from "./env.js";
import { logger } from "./logger.js";

export const redis = new Redis({
  host: env.REDIS_HOST,
  port: env.REDIS_PORT,

  password: env.REDIS_PASSWORD || undefined,

  keyPrefix: env.REDIS_KEY_PREFIX,

  lazyConnect: true,
  enableOfflineQueue: false,

  connectTimeout: 3000,
  commandTimeout: 3000,
  maxRetriesPerRequest: 1,

  retryStrategy(times) {
    return Math.min(times * 250, 5000);
  },
});

redis.on("error", () => {
  logger.warn("Redis connection error");
});

let connectionAttempt: Promise<void> | undefined;

export async function checkRedis(): Promise<boolean> {
  try {
    if (redis.status === "wait" || redis.status === "end") {
      connectionAttempt ??= redis.connect().finally(() => {
        connectionAttempt = undefined;
      });

      await connectionAttempt;
    } else if (connectionAttempt) {
      await connectionAttempt;
    }

    if (redis.status !== "ready") {
      return false;
    }

    return await redis.ping() === "PONG";
  } catch {
    logger.warn("Redis health check failed");
    return false;
  }
}

export function closeRedis(): void {
  redis.disconnect();
}
