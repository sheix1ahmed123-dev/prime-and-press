import { Router, type Request } from "express";
import type { Pool } from "pg";
import { ZodError } from "zod";

import {
    WorkforceService
} from "../modules/workforce/workforce.service.js";

import {
    SellingError
} from "../modules/selling/selling.service.js";

export function createWorkforceRoutes(
    db: Pool,
    signingKey: Uint8Array,
    accessToken: (request: Request) => string
): Router {
    const router = Router();

    const service = new WorkforceService(db, signingKey);

    router.use((_req, res, next) => {
        res.setHeader("Cache-Control", "no-store");
        next();
    });

    router.get("/self/profile", async (req, res, next) => {
        try {
            const data = await service.selfProfile(
                accessToken(req)
            );

            res.json({ success: true, data });
        } catch (error) {
            if (error instanceof SellingError) {
                res.status(error.status).json({
                    success: false,
                    error: {
                        code: error.code,
                        message: error.message
                    }
                });
                return;
            }

            next(error);
        }
    });

    router.get("/:resource", async (req, res, next) => {
        try {
            const data = await service.list(
                accessToken(req),
                String(req.params.resource),
                req.query
            );

            res.json({ success: true, data });
        } catch (error) {
            if (error instanceof ZodError) {
                res.status(400).json({
                    success: false,
                    error: {
                        code: "INVALID_QUERY",
                        message: "Invalid workforce query"
                    }
                });
                return;
            }

            if (error instanceof SellingError) {
                res.status(error.status).json({
                    success: false,
                    error: {
                        code: error.code,
                        message: error.message
                    }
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
                code: "WORKFORCE_OPERATION_DISABLED",
                message: "This workforce operation is not enabled"
            }
        });
    });

    return router;
}
