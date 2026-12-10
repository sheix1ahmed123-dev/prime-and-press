import { Router } from "express";

export const healthRouter = Router();

healthRouter.get("/", (_req, res) => {
  res.setHeader("Cache-Control", "no-store");

  res.status(200).json({
    success: true,
    data: {
      status: "ok",
      service: "prime-and-press-api",
      version: "0.1.0",
      timestamp: new Date().toISOString(),
    },
    requestId: res.locals.requestId,
  });
});
