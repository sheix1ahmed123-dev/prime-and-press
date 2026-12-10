import pino from "pino";
import { env } from "./env.js";

export const logger = pino({
  level: env.LOG_LEVEL,

  base: {
    service: "prime-and-press-api",
    environment: env.NODE_ENV,
  },

  timestamp: pino.stdTimeFunctions.isoTime,

  redact: {
    paths: [
      "password",
      "token",
      "authorization",
      "req.headers.authorization",
      "req.headers.cookie",
      "res.headers.set-cookie",
      "req.body.password",
      "req.body.token",
      "req.body.refreshToken",
      "DB_PASSWORD",
      "REDIS_PASSWORD",
    ],
    censor: "[REDACTED]",
  },
});
