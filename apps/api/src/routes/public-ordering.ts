import { Router } from "express";
import { z } from "zod";
import type { Pool } from "pg";

import {
  PublicOrderingError,
  PublicOrderingService,
} from "../modules/public-ordering/public-ordering.service.js";

import {
  publicOrderSchema,
} from "../modules/public-ordering/public-ordering.schemas.js";

const branchIdSchema = z.string().uuid();
const submissionIdSchema = z.string().uuid();

const idempotencySchema = z.string()
  .trim()
  .min(16)
  .max(128)
  .regex(/^[A-Za-z0-9._:-]+$/);

export function createPublicOrderingRoutes(db: Pool) {
  const router = Router();
  const service = new PublicOrderingService(db);

  router.get("/qr/:token", async (req, res, next) => {
    try {
      const token = z.string()
        .trim()
        .min(32)
        .max(256)
        .regex(/^[A-Za-z0-9_-]+$/)
        .safeParse(req.params.token);

      if (!token.success) {
        res.status(400).json({
          success: false,
          error: {
            code: "INVALID_QR_TOKEN",
            message: "Valid table QR code required",
          },
        });
        return;
      }

      const context = await service.resolveQr(token.data);

      if (!context) {
        res.status(404).json({
          success: false,
          error: {
            code: "TABLE_QR_NOT_FOUND",
            message: "Table QR code is invalid or unavailable",
          },
        });
        return;
      }

      res.status(200).json({
        success: true,
        data: context,
      });
    } catch (error) {
      next(error);
    }
  });
  router.get("/branches", async (_req, res, next) => {
    try {
      const branches = await service.branches();

      res.status(200).json({
        success: true,
        data: branches,
      });
    } catch (error) {
      next(error);
    }
  });

  router.get(
    "/branches/:branchId/menu",
    async (req, res, next) => {
      try {
        const parsed = branchIdSchema.safeParse(
          req.params.branchId,
        );

        if (!parsed.success) {
          res.status(400).json({
            success: false,
            error: {
              code: "INVALID_BRANCH_ID",
              message: "Valid branch identifier required",
            },
          });
          return;
        }

        const menu = await service.menu(parsed.data);

        if (!menu) {
          res.status(404).json({
            success: false,
            error: {
              code: "BRANCH_NOT_FOUND",
              message: "Active branch not found",
            },
          });
          return;
        }

        res.status(200).json({
          success: true,
          data: menu,
        });
      } catch (error) {
        next(error);
      }
    },
  );

  router.get(
    "/orders/:submissionId/status",
    async (req, res, next) => {
      try {
        const submissionId =
          submissionIdSchema.safeParse(
            req.params.submissionId,
          );

        const key = idempotencySchema.safeParse(
          req.header("Idempotency-Key"),
        );

        if (!submissionId.success || !key.success) {
          res.status(400).json({
            success: false,
            error: {
              code: "INVALID_ORDER_STATUS_REQUEST",
              message:
                "Valid order identifier and Idempotency-Key are required",
            },
          });
          return;
        }

        const status = await service.status(
          submissionId.data,
          key.data,
        );

        if (!status) {
          res.status(404).json({
            success: false,
            error: {
              code: "ORDER_NOT_FOUND",
              message: "Order was not found",
            },
          });
          return;
        }

        res.status(200).json({
          success: true,
          data: status,
        });
      } catch (error) {
        next(error);
      }
    },
  );
  router.post("/orders", async (req, res, next) => {
    try {
      const key = idempotencySchema.safeParse(
        req.header("Idempotency-Key"),
      );

      if (!key.success) {
        res.status(400).json({
          success: false,
          error: {
            code: "INVALID_IDEMPOTENCY_KEY",
            message:
              "Valid Idempotency-Key header required",
          },
        });
        return;
      }

      const input = publicOrderSchema.safeParse(req.body);

      if (!input.success) {
        res.status(400).json({
          success: false,
          error: {
            code: "INVALID_ORDER",
            message: "Order request is invalid",
          },
        });
        return;
      }

      const result = await service.submit(
        input.data,
        key.data,
      );

      res
        .status(result.duplicate ? 200 : 202)
        .json({
          success: true,
          data: result,
        });
    } catch (error) {
      if (error instanceof PublicOrderingError) {
        res.status(error.status).json({
          success: false,
          error: {
            code: error.code,
            message: error.message,
          },
        });
        return;
      }

      next(error);
    }
  });

  return router;
}
