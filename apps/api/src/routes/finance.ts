import { Router, type Request } from "express";
import type { Pool } from "pg";
import { ZodError } from "zod";
import { AuthorizationService } from "../modules/access/authorization.js";
import { FinanceService } from "../modules/finance/finance.service.js";
import { CashPaymentService } from "../modules/finance/cash-payment.service.js";
import { SellingError } from "../modules/selling/selling.service.js";

type SigningKey = ConstructorParameters<typeof AuthorizationService>[1];

export function createFinanceRoutes(
  db: Pool,
  signingKey: SigningKey,
  accessToken: (req: Request) => string,
) {
  const router = Router();
  const service = new FinanceService(db,signingKey);

  const cashPayments = new CashPaymentService(db, signingKey);

  router.post("/cash-settlement", async (req, res, next) => {
    res.setHeader("Cache-Control", "no-store");

    try {
      const token = accessToken(req);

      const data = await cashPayments.settle(
        token,
        req.body,
        res.locals.requestId,
      );

      res.status(201).json({
        success: true,
        data,
        requestId: res.locals.requestId,
      });

    } catch (error) {
      if (error instanceof ZodError) {
        res.status(400).json({
          success: false,
          error: {
            code: "INVALID_SETTLEMENT_REQUEST",
            message: "Invalid cash settlement request",
          },
          requestId: res.locals.requestId,
        });
        return;
      }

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


  router.get("/:resource", async (req,res,next) => {
    try {
      const data = await service.list(
        accessToken(req),
        req.params.resource,
        req.query
      );

      res.status(200).json({
        success: true,
        data,
      });
    } catch (error) {
      if (error instanceof ZodError) {
        next(new SellingError(
          400,"INVALID_FINANCE_REQUEST","Invalid finance request."
        ));
        return;
      }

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
