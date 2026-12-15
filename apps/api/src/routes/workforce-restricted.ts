import { Router } from "express";

export function createRestrictedWorkforceRoutes(): Router {
    const router = Router();

    router.use((_req, res) => {
        res.setHeader("Cache-Control", "no-store");

        res.status(503).json({
            success: false,
            error: {
                code: "WORKFORCE_NOT_ENABLED",
                message: "Workforce operations are not enabled"
            }
        });
    });

    return router;
}
