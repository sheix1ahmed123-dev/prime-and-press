import type {
  ErrorRequestHandler,
  RequestHandler,
} from "express";

import { logger } from "../../config/logger.js";

export const notFound: RequestHandler = (
  _req,
  res
) => {
  res.status(404).json({
    success: false,
    error: {
      code: "NOT_FOUND",
      message: "The requested endpoint does not exist.",
    },
    requestId: res.locals.requestId,
  });
};

export const errorHandler: ErrorRequestHandler = (
  error: unknown,
  _req,
  res,
  next
) => {
  if (res.headersSent) {
    next(error);
    return;
  }

  const details =
    typeof error === "object" && error !== null
      ? error as {
          type?: string;
          status?: number;
        }
      : {};

  const invalidJson =
    details.type === "entity.parse.failed";

  const tooLarge =
    details.type === "entity.too.large";

  const status = invalidJson ? 400 : tooLarge ? 413 : 500;

  const code = invalidJson
    ? "INVALID_JSON"
    : tooLarge
      ? "PAYLOAD_TOO_LARGE"
      : "INTERNAL_SERVER_ERROR";

  const message = invalidJson
    ? "The request contains invalid JSON."
    : tooLarge
      ? "The request payload is too large."
      : "An unexpected error occurred.";

  logger[status === 500 ? "error" : "warn"]({
    requestId: res.locals.requestId,
    status,
    code,
  }, "Request failed");

  res.status(status).json({
    success: false,
    error: {
      code,
      message,
    },
    requestId: res.locals.requestId,
  });
};
