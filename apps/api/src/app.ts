import express from "express";
import helmet from "helmet";
import cors from "cors";

import { env } from "./config/env.js";
import { logger } from "./config/logger.js";

import { requestId } from "./shared/middleware/request-id.js";

import {
  notFound,
  errorHandler,
} from "./shared/middleware/error-handler.js";

import { healthRouter } from "./routes/health.js";
import { readinessRouter } from "./routes/readiness.js";

type AppRouters = {
  staff?: express.Router;
  publicOrdering?: express.Router;
};

export function createApp(routers: AppRouters = {}) {
  const app = express();

  app.disable("x-powered-by");

  app.use(requestId);

  app.use((req, res, next) => {
    const startedAt = Date.now();

    res.on("finish", () => {
      logger.info({
        requestId: res.locals.requestId,
        method: req.method,
        statusCode: res.statusCode,
        durationMs: Date.now() - startedAt,
      }, "Request completed");
    });

    next();
  });

  app.use(helmet());

  app.use(cors({
    origin(origin, callback) {
      const allowed =
        !origin || env.CORS_ORIGINS.includes(origin);

      callback(null, allowed);
    },

    credentials: true,

    methods: [
      "GET",
      "POST",
      "PUT",
      "PATCH",
      "DELETE",
      "OPTIONS",
    ],

    allowedHeaders: [
      "Content-Type",
      "Authorization",
      "Idempotency-Key",
    ],

    exposedHeaders: [
      "X-Request-ID",
    ],
  }));

  app.use(express.json({
    limit: "1mb",
  }));

  app.use(express.urlencoded({
    extended: false,
    limit: "1mb",
  }));

  app.use("/api/v1/health", healthRouter);
  app.use("/api/v1/ready", readinessRouter);

  if (routers.publicOrdering) {
    app.use(
      "/api/v1/public",
      routers.publicOrdering,
    );
  }

  if (routers.staff) {
    app.use(
      "/api/v1/staff",
      routers.staff,
    );
  }

  app.use(notFound);
  app.use(errorHandler);

  return app;
}
