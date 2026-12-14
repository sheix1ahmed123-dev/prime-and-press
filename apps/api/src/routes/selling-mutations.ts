import { Router, type Request } from "express";
import type { Pool } from "pg";

import {
  AuthorizationService,
} from "../modules/access/authorization.js";

import {
  OrderService,
} from "../modules/selling/order.service.js";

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

// Fail closed until authenticated integration verification.
const mutationAccessEnabled: boolean = false;

export function createSellingMutationRoutes(
  db: Pool,
  signingKey: SigningKey,
  accessToken: (req: Request) => string,
) {
  const router = Router();

  const orders = new OrderService(db, signingKey);
  const dispatch = new KitchenDispatchService(db, signingKey);
  const preparation = new KitchenPreparationService(
    db, signingKey,
  );

  function requireEnabled() {
    if (!mutationAccessEnabled) {
      throw new SellingError(
        503,
        "SELLING_MUTATIONS_DISABLED",
        "Selling operations are awaiting verification",
      );
    }
  }

  router.post("/orders/create", async (req, res, next) => {
    try {
      const token = accessToken(req);
      requireEnabled();

      const data = await orders.create(
        token,
        req.body,
        req.get("x-request-id"),
      );

      res.status(201).json({
        success: true,
        data,
      });
    } catch (error) {
      next(error);
    }
  });

  router.post("/orders/dispatch", async (req, res, next) => {
    try {
      const token = accessToken(req);
      requireEnabled();

      const data = await dispatch.dispatch(
        token,
        req.body,
        req.get("x-request-id"),
      );

      res.json({
        success: true,
        data,
      });
    } catch (error) {
      next(error);
    }
  });

  router.post("/kitchen/progress", async (req, res, next) => {
    try {
      const token = accessToken(req);
      requireEnabled();

      const data = await preparation.execute(
        token,
        req.body,
        req.get("x-request-id"),
      );

      res.json({
        success: true,
        data,
      });
    } catch (error) {
      next(error);
    }
  });

  return router;
}