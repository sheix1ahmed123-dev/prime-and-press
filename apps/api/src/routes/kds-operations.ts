import { randomUUID } from "node:crypto";
import { Router, type Request } from "express";
import type { Pool } from "pg";

import {
  AuthorizationService,
} from "../modules/access/authorization.js";

import {
  KitchenDispatchService,
} from "../modules/selling/kitchen-dispatch.service.js";

import {
  KitchenPreparationService,
} from "../modules/selling/kitchen-preparation.service.js";

import {
  SellingError,
} from "../modules/selling/selling.service.js";

type SigningKey =
  ConstructorParameters<typeof AuthorizationService>[1];

export function createKdsOperationalRoutes(
  db: Pool,
  signingKey: SigningKey,
  accessToken: (req: Request) => string,
) {
  const router = Router();

  const dispatch = new KitchenDispatchService(db, signingKey);
  const preparation = new KitchenPreparationService(db, signingKey);

  router.post("/dispatch", async (req, res, next) => {
    try {
      const data = await dispatch.dispatch(
        accessToken(req),
        {
          branchId: req.body?.branchId,
          orderId: req.body?.orderId,
          version: req.body?.version,
          dispatchId: randomUUID(),
        },
        req.get("x-request-id"),
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (error instanceof SellingError) {
        res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: error.message,
          },
          requestId: res.locals.requestId,
        });
        return;
      }

      next(error);
    }
  });

  router.post("/progress", async (req, res, next) => {
    try {
      const data = await preparation.execute(
        accessToken(req),
        req.body,
        req.get("x-request-id"),
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (error instanceof SellingError) {
        res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: error.message,
          },
          requestId: res.locals.requestId,
        });
        return;
      }

      next(error);
    }
  });

  return router;
}
