import { Router, type Request } from "express";
import type { Pool } from "pg";
import { ZodError } from "zod";
import { AuthorizationService } from "../modules/access/authorization.js";
import { SellingError } from "../modules/selling/selling.service.js";
import { SupplyChainService } from "../modules/supply-chain/supply-chain.service.js";

export function createSupplyChainRoutes(
  db: Pool,
  signingKey: ConstructorParameters<typeof AuthorizationService>[1],
  accessToken: (request: Request) => string,
) {
  const router = Router();
  const service = new SupplyChainService(db, signingKey);

  router.get("/:resource", async (req, res, next) => {
    try {
      const data = await service.list(
        accessToken(req),
        String(req.params.resource),
        req.query,
      );

      res.json({ success: true, data });
    } catch (error) {
      if (error instanceof ZodError) {
        res.status(400).json({
          success: false,
          error: {
            code: "INVALID_SUPPLY_QUERY",
            message: "Invalid supply chain query",
          },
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
        });
        return;
      }

      next(error);
    }
  });

  return router;
}
