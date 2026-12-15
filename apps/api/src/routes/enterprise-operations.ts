import { Router } from "express";
import type { Request } from "express";
import type { Pool } from "pg";

import {
  EnterpriseOperationsService,
  EnterpriseError
} from "../modules/enterprise-operations/enterprise-operations.service.js";

export function createEnterpriseOperationsRoutes(
  db: Pool,
  signingKey: Uint8Array,
  accessToken: (request: Request) => string
) {
  const router = Router();

  const service = new EnterpriseOperationsService(
    db,
    signingKey
  );

  router.use((_req, res, next) => {
    res.setHeader("Cache-Control", "no-store");
    next();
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
      if (error instanceof EnterpriseError) {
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
        message: "Enterprise operational writes are disabled."
      },
      requestId: res.locals.requestId
    });
  });

  return router;
}
