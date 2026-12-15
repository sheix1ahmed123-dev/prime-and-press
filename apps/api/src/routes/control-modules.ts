import { Router } from "express";
import type { Request } from "express";
import type { Pool } from "pg";

import {
  ControlModulesService,
  ControlError
} from "../modules/control-modules/control-modules.service.js";

export function createControlModulesRoutes(
  db: Pool,
  signingKey: Uint8Array,
  accessToken: (request: Request) => string
) {
  const router = Router();

  const service = new ControlModulesService(
    db, signingKey
  );

  router.use((_req, res, next) => {
    res.setHeader("Cache-Control", "no-store");
    next();
  });

  // Restricted resources expose read-only HTTP methods.
  router.use((req, res, next) => {
    if (["GET", "HEAD", "OPTIONS"].includes(req.method)) {
      return next();
    }

    res.setHeader("Allow", "GET, HEAD, OPTIONS");
    res.setHeader("Cache-Control", "no-store");

    return res.status(405).json({
      success: false,
      error: {
        code: "METHOD_NOT_ALLOWED",
        message: "This resource is read-only."
      }
    });
  });

  router.get("/:resource", async (req, res, next) => {
    try {
      const token = accessToken(req);

      const data = await service.list(
        token,
        String(req.params.resource),
        req.query
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId
      });

    } catch (error) {
      if (error instanceof ControlError) {
        res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: error.message
          },
          requestId: res.locals.requestId
        });

        return;
      }

      next(error);
    }
  });

  router.use((_req, res) => {
    res.status(503).json({
      success: false,
      error: {
        code: "OPERATION_DISABLED",
        message: "Control module operational writes are disabled."
      },
      requestId: res.locals.requestId
    });
  });

  return router;
}
