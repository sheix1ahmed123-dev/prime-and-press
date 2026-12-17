import { createApp } from "./app.js";
import { env } from "./config/env.js";
import { logger } from "./config/logger.js";
import {
  database,
  closeDatabase,
} from "./config/database.js";
import { closeRedis } from "./config/redis.js";

import { createAuthResources } from "./config/auth.js";
import { createStaffRoutes } from "./routes/staff.js";
import {
  createPublicOrderingRoutes,
} from "./routes/public-ordering.js";

// Development integration only.
// Production activation requires security release approval.
const authResources = env.NODE_ENV === "development"
  ? createAuthResources()
  : undefined;

const app = createApp({
  staff: authResources
    ? createStaffRoutes(authResources)
    : undefined,

  publicOrdering:
    createPublicOrderingRoutes(database),
});

const server = app.listen(
  env.PORT,
  env.HOST,
  () => {
    logger.info({
      host: env.HOST,
      port: env.PORT,
      environment: env.NODE_ENV,
    }, "Prime & Press API started");
  },
);

server.on("error", (error: NodeJS.ErrnoException) => {
  logger.fatal({
    code: error.code,
  }, "API server failed to start");

  process.exit(1);
});

let shuttingDown = false;

function shutdown(signal: string) {
  if (shuttingDown) return;

  shuttingDown = true;

  logger.info({ signal }, "Graceful shutdown started");

  const timeout = setTimeout(() => {
    logger.error("Graceful shutdown timed out");
    process.exit(1);
  }, 10000);

  timeout.unref();

  server.close(async error => {
    if (error) {
      logger.error("Server shutdown failed");
      process.exit(1);
    }

    try {
      closeRedis();
      await closeDatabase();
      await authResources?.close();
    } catch {
      logger.error("Dependency shutdown failed");
      process.exit(1);
    }

    clearTimeout(timeout);

    logger.info("API server stopped");
    process.exit(0);
  });
}

process.on("SIGINT", () => shutdown("SIGINT"));
process.on("SIGTERM", () => shutdown("SIGTERM"));
