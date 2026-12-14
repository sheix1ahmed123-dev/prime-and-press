import { SellingQueryService } from "../modules/selling/selling-query.service.js";
import { OperationsService } from "../modules/selling/operations.service.js";
import { Router, type Request } from "express";
import type { Pool } from "pg";
import {
  SellingService,
  SellingError,
} from "../modules/selling/selling.service.js";

import {
  sellingResourceSchema,
  sellingQuerySchema,
  sellingIdSchema,
} from "../modules/selling/selling.schemas.js";

export function createSellingRoutes(
  db: Pool,
  signingKey: ConstructorParameters<typeof SellingService>[1],
  accessToken: (req: Request) => string,
) {
  const router = Router();
  const service = new SellingService(db, signingKey);

  const operations = new OperationsService(db, signingKey);

  router.get("/operations/list", async (req, res, next) => {
    try {
      const data = await operations.list(
        accessToken(req), req.query,
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

  router.post("/operations/execute", async (req, res, next) => {
    try {
      const data = await operations.execute(
        accessToken(req),
        req.body,
        req.get("x-request-id"),
      );

      res.status(201).json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

const sellingQuery = new SellingQueryService(db, signingKey);

  router.get("/workflow/list", async (req, res, next) => {
    try {
      const data = await sellingQuery.list(
        accessToken(req), req.query,
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

  router.get("/workflow/detail", async (req, res, next) => {
    try {
      const data = await sellingQuery.detail(
        accessToken(req), req.query,
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

router.get("/:resource", async (req, res, next) => {
    try {
      const token = accessToken(req);

      const data = await service.list(
        token,
        sellingResourceSchema.parse(req.params.resource),
        sellingQuerySchema.parse(req.query),
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

  router.post("/:resource", async (req, res, next) => {
    try {
      const token = accessToken(req);

      const data = await service.save(
        token,
        sellingResourceSchema.parse(req.params.resource),
        req.body,
        req.get("x-request-id"),
      );

      res.status(201).json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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

  router.patch("/:resource/:id", async (req, res, next) => {
    try {
      const token = accessToken(req);

      const data = await service.save(
        token,
        sellingResourceSchema.parse(req.params.resource),
        req.body,
        req.get("x-request-id"),
        sellingIdSchema.parse(req.params.id),
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof SellingError) {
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