import { Router } from "express";

import { checkDatabase } from "../config/database.js";
import { checkRedis } from "../config/redis.js";

export const readinessRouter = Router();

readinessRouter.get("/", async (_req, res) => {
  const [databaseReady, redisReady] = await Promise.all([
    checkDatabase(),
    checkRedis(),
  ]);

  const ready = databaseReady && redisReady;

  res.setHeader("Cache-Control", "no-store");

  res.status(ready ? 200 : 503).json({
    success: ready,

    data: {
      status: ready ? "ready" : "not_ready",

      dependencies: {
        postgresql: databaseReady ? "up" : "down",
        redis: redisReady ? "up" : "down",
      },

      timestamp: new Date().toISOString(),
    },

    requestId: res.locals.requestId,
  });
});
