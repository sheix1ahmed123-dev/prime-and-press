import { randomUUID } from "node:crypto";

import {
  Router,
  type Request,
} from "express";

import type { Pool } from "pg";

import {
  ZodError,
} from "zod";

import {
  AuthorizationService,
} from "../modules/access/authorization.js";

import {
  PublicOrderReceptionService,
} from "../modules/public-ordering/public-order-reception.service.js";

import {
  SellingError,
} from "../modules/selling/selling.service.js";

import {
  KitchenDispatchService,
} from "../modules/selling/kitchen-dispatch.service.js";

type SigningKey =
  ConstructorParameters<typeof AuthorizationService>[1];

export function createPublicOrderReceptionRoutes(
  db: Pool,
  signingKey: SigningKey,
  accessToken: (req: Request) => string,
) {
  const router = Router();

  const service = new PublicOrderReceptionService(
    db,
    signingKey,
  );

  const kitchenDispatch = new KitchenDispatchService(
    db,
    signingKey,
  );

  function handle(
    error: unknown,
    res: Parameters<
      Parameters<typeof router.get>[1]
    >[1],
  ) {
    if (error instanceof SellingError) {
      res.status(error.status).json({
        success: false,
        error: {
          code: error.code,
          message: error.message,
        },
        requestId: res.locals.requestId,
      });

      return true;
    }

    if (error instanceof ZodError) {
      res.status(400).json({
        success: false,
        error: {
          code: "INVALID_INPUT",
          message: "Invalid request parameters",
        },
        requestId: res.locals.requestId,
      });

      return true;
    }

    return false;
  }

  router.get("/", async (req, res, next) => {
    try {
      const data = await service.list(
        accessToken(req),
        req.query,
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (!handle(error, res)) next(error);
    }
  });

  router.get("/:id", async (req, res, next) => {
    try {
      const data = await service.detail(
        accessToken(req),
        {
          branchId: req.query.branchId,
          id: req.params.id,
        },
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (!handle(error, res)) next(error);
    }
  });

  router.post("/:id/accept", async (req, res, next) => {
    try {
      const token = accessToken(req);

      const accepted = await service.accept(
        token,
        {
          ...req.body,
          id: req.params.id,
        },
        req.get("x-request-id"),
      );

      let kitchenDispatchResult: unknown = null;
      let kitchenDispatchPending = false;
      let kitchenDispatchError: string | null = null;

      try {
        const orderState = await db.query(
          `SELECT id,branch_id,status,payment_status,version
           FROM selling.orders
           WHERE id = $1
             AND branch_id = $2
           LIMIT 1`,
          [
            accepted.orderId,
            req.body.branchId,
          ],
        );

        const order = orderState.rows[0];

        if (!order) {
          throw new Error(
            "Accepted selling order could not be loaded for kitchen dispatch",
          );
        }

        if (
          order.status !== "DRAFT" ||
          order.payment_status !== "UNPAID"
        ) {
          throw new Error(
            "Accepted order is not in dispatchable DRAFT/UNPAID state",
          );
        }

        kitchenDispatchResult = await kitchenDispatch.dispatch(
          token,
          {
            branchId: order.branch_id,
            orderId: order.id,
            dispatchId: randomUUID(),
            version: Number(order.version),
          },
          req.get("x-request-id"),
        );
      } catch (dispatchError) {
        kitchenDispatchPending = true;

        kitchenDispatchError =
          dispatchError instanceof Error
            ? dispatchError.message
            : "Kitchen dispatch failed";
      }

      res.json({
        success: true,
        data: {
          ...accepted,
          kitchenDispatch: kitchenDispatchResult,
          kitchenDispatchPending,
          kitchenDispatchError,
        },
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (!handle(error, res)) next(error);
    }
  });
  router.post("/:id/reject", async (req, res, next) => {
    try {
      const data = await service.reject(
        accessToken(req),
        {
          ...req.body,
          id: req.params.id,
        },
        req.get("x-request-id"),
      );

      res.json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });
    } catch (error) {
      if (!handle(error, res)) next(error);
    }
  });

  return router;
}
