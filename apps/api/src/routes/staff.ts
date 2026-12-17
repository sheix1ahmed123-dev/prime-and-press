import { createControlModulesRoutes } from "./control-modules.js";
import { createIntegrationsRoutes } from "./integrations.js";
import { createEnterpriseOperationsRoutes } from "./enterprise-operations.js";
import { createCustomerChannelsRoutes } from "./customer-channels.js";
import { createWorkforceRoutes } from "./workforce.js";
import { createSupplyChainRoutes } from "./supply-chain.js";
import { createFinanceRoutes } from "./finance.js";
import { createSellingMutationRoutes } from "./selling-mutations.js";
import { createSellingRoutes } from "./selling.js";
import { createPublicOrderReceptionRoutes } from "./public-order-reception.js";
import { createKdsOperationalRoutes } from "./kds-operations.js";
import { createCatalogRoutes } from "./catalog.js";
import { ActivationService } from "../modules/auth/activation.service.js";
import { createHash } from "node:crypto";
import { SettingsService } from "../modules/administration/settings.service.js";
import { AdministrationService } from "../modules/administration/administration.service.js";
import { StaffManagementService } from "../modules/access/staff-management.service.js";
import { ManagementService, ManagementError, type Operation }
  from "../modules/organization/management.service.js";
import { Router } from "express";
import type { Request, Response, NextFunction } from "express";
import cookieParser from "cookie-parser";
import { ZodError } from "zod";

import { env } from "../config/env.js";
import { database } from "../config/database.js";
import { redis, checkRedis } from "../config/redis.js";
import { createAuthResources } from "../config/auth.js";

import {
  AuthenticationService,
  AuthenticationError
} from "../modules/auth/authentication.service.js";

import {
  SessionLifecycleService
} from "../modules/auth/session-lifecycle.service.js";

import {
  LoginRateLimiter
} from "../modules/auth/rate-limiter.js";

import {
  AuthorizationService,
  AuthorizationError
} from "../modules/access/authorization.js";

import {
  OrganizationService
} from "../modules/organization/organization.service.js";

import {
  verifyAccessToken
} from "../modules/auth/tokens.js";

import {
  resolveActiveSession
} from "../modules/auth/session.js";

const ACCESS = "pp_staff_access";
const REFRESH = "pp_staff_refresh";

export function createStaffRoutes(
  resources: ReturnType<typeof createAuthResources>
) {
  const router = Router();

  const limiter = new LoginRateLimiter(
    redis,
    resources.identifierKey
  );

  const auth = new AuthenticationService(
    resources.pool,
    resources.signingKey,
    resources.mfaEncryptionKey,
    limiter
  );

  const lifecycle = new SessionLifecycleService(
    resources.pool,
    resources.signingKey
  );

  const authorization = new AuthorizationService(
    database,
    resources.signingKey
  );

  const organization = new OrganizationService(database);

  const cookieOptions = {
    httpOnly: true,
    secure: env.NODE_ENV === "production",
    sameSite: "strict" as const
  };

  function success(res: Response, data: unknown) {
    return res.json({
      success: true,
      data,
      requestId: res.locals.requestId
    });
  }

  function failure(
    res: Response,
    status: number,
    code: string,
    message: string
  ) {
    return res.status(status).json({
      success: false,
      error: { code, message },
      requestId: res.locals.requestId
    });
  }

  router.use(cookieParser());

  router.use((req, res, next) => {
    res.setHeader("Cache-Control", "no-store");

    if (!["GET", "HEAD", "OPTIONS"].includes(req.method)) {
      const origin = req.get("origin");

      if (!origin || !env.CORS_ORIGINS.includes(origin)) {
        return failure(
          res, 403, "ORIGIN_DENIED",
          "Request origin is not allowed."
        );
      }

      if (!req.is("application/json")) {
        return failure(
          res, 415, "INVALID_CONTENT_TYPE",
          "JSON content is required."
        );
      }
    }

    next();
  });

  function setCookies(
    res: Response,
    result: {
      accessToken: string;
      refreshToken: string;
      expiresAt: Date;
    }
  ) {
    res.cookie(ACCESS, result.accessToken, {
      ...cookieOptions,
      path: "/api/v1/staff",
      maxAge: 15 * 60 * 1000
    });

    res.cookie(REFRESH, result.refreshToken, {
      ...cookieOptions,
      path: "/api/v1/staff/auth",
      maxAge: Math.max(
        0,
        result.expiresAt.getTime() - Date.now()
      )
    });
  }

  function clearCookies(res: Response) {
    res.clearCookie(ACCESS, {
      ...cookieOptions,
      path: "/api/v1/staff"
    });

    res.clearCookie(REFRESH, {
      ...cookieOptions,
      path: "/api/v1/staff/auth"
    });
  }

  function accessToken(req: Request): string {
    const token = req.cookies?.[ACCESS];

    if (typeof token !== "string") {
      throw new AuthenticationError();
    }

    return token;
  }

  router.use(
    "/catalog",
    createCatalogRoutes(database, resources.signingKey, accessToken)
  );

  router.use(
    "/finance",
    createFinanceRoutes(database, resources.signingKey, accessToken),
  );

  router.use("/customer-channels", createCustomerChannelsRoutes(database, resources.signingKey, accessToken));
  router.use("/enterprise-operations", createEnterpriseOperationsRoutes(database, resources.signingKey, accessToken));
  router.use("/control-modules", createControlModulesRoutes(database, resources.signingKey, accessToken));
    router.use("/integrations", createIntegrationsRoutes(database, resources.signingKey, accessToken));
  router.use("/workforce", createWorkforceRoutes(database, resources.signingKey, accessToken));
    router.use("/supply-chain", createSupplyChainRoutes(database, resources.signingKey, accessToken));

router.use(
  "/selling/kds",
  createKdsOperationalRoutes(
    database,
    resources.signingKey,
    accessToken,
  ),
);
router.use("/selling/mutations",
    createSellingMutationRoutes(database, resources.signingKey, accessToken),
  );

    router.use(
    "/selling/incoming-orders",
    createPublicOrderReceptionRoutes(
      database,
      resources.signingKey,
      accessToken
    )
  );
router.use(
  "/selling",
  createSellingRoutes(database, resources.signingKey, accessToken),
);
async function activeIdentity(req: Request) {
    const claims = await verifyAccessToken(
      accessToken(req),
      resources.signingKey
    ).catch(() => {
      throw new AuthenticationError();
    });

    const session = await resolveActiveSession(
      database,
      claims
    );

    if (!session) {
      throw new AuthenticationError();
    }

    return { claims, session };
  }

  router.post("/auth/login", async (req, res) => {
    if (!await checkRedis()) {
      return failure(
        res, 503, "AUTH_UNAVAILABLE",
        "Authentication is temporarily unavailable."
      );
    }

    const result = await auth.login(
      req.body,
      req.ip ?? req.socket.remoteAddress ?? "unknown"
    );

    setCookies(res, result);

    return success(res, {
      authenticated: true
    });
  });

  router.post("/auth/refresh", async (req, res) => {
    const token = req.cookies?.[REFRESH];

    if (typeof token !== "string") {
      throw new AuthenticationError();
    }

    const result = await lifecycle.refresh(token);

    setCookies(res, result);

    return success(res, {
      authenticated: true
    });
  });

  router.get("/auth/me", async (req, res) => {
    const { claims, session } = await activeIdentity(req);

    return success(res, {
      userId: claims.sub,
      companyId: claims.cid,
      displayName: session.display_name,
      mfaVerified: session.mfa_verified_at !== null
    });
  });

  router.post("/auth/logout", async (req, res) => {
    let identity;

    try {
      identity = await activeIdentity(req);
    } catch (error) {
      if (!(error instanceof AuthenticationError)) {
        throw error;
      }

      const token = req.cookies?.[REFRESH];

      if (typeof token === "string") {
        try {
          const result = await lifecycle.refresh(token);

          const claims = await verifyAccessToken(
            result.accessToken,
            resources.signingKey
          );

          await lifecycle.revokeSession(
            claims.cid,
            claims.sub,
            claims.sid
          );
        } catch (refreshError) {
          if (!(refreshError instanceof AuthenticationError)) {
            throw refreshError;
          }
        }
      }
    }

    if (identity) {
      await lifecycle.revokeSession(
        identity.claims.cid,
        identity.claims.sub,
        identity.claims.sid
      );
    }

    clearCookies(res);

    return success(res, {
      authenticated: false
    });
  });

  router.get("/company", async (req, res) => {
    const grant = await authorization.authorize(
      accessToken(req),
      "organization.company.read"
    );

    return success(
      res,
      await organization.getCompany(grant.scope)
    );
  });

  router.get("/brands", async (req, res) => {
    const grant = await authorization.authorize(
      accessToken(req),
      "organization.brands.read"
    );

    return success(
      res,
      await organization.listBrands(
        grant.scope,
        req.query
      )
    );
  });

  router.get("/branches", async (req, res) => {
    const grant = await authorization.authorize(
      accessToken(req),
      "organization.branches.read"
    );

    return success(
      res,
      await organization.listBranches(
        grant.scope,
        req.query
      )
    );
  });

  const activationService = new ActivationService(
    database,
    resources.pool,
    resources.signingKey
  );

  router.post("/users/:id/invite", async (req, res) => {
    const invitation = await activationService.issue(
      accessToken(req),
      req.params.id,
      res.locals.requestId
    );

    return success(res, invitation);
  });

  router.post("/auth/activate", async (req, res) => {
    const ip = req.ip ?? req.socket.remoteAddress ?? "unknown";

    const key = "prime-and-press:activation:" +
      createHash("sha256").update(ip).digest("hex");

    const attempts = Number(await redis.eval(
      `local count = redis.call('INCR', KEYS[1])
       if count == 1 then
         redis.call('EXPIRE', KEYS[1], 900)
       end
       return count`,
      1,
      key
    ));

    if (attempts > 10) {
      throw new ManagementError(
        429,
        "TRY_AGAIN_LATER"
      );
    }

    return success(
      res,
      await activationService.activate(
        req.body,
        res.locals.requestId
      )
    );
  });

  const staffManagement = new StaffManagementService(
    database,
    resources.signingKey
  );

  router.post("/users", async (req, res) => {
    const record = await staffManagement.save(
      accessToken(req),
      req.body,
      undefined,
      res.locals.requestId
    );

    res.status(201);
    return success(res, record);
  });

  router.patch("/users/:id", async (req, res) => {
    return success(
      res,
      await staffManagement.save(
        accessToken(req),
        req.body,
        req.params.id,
        res.locals.requestId
      )
    );
  });

  const settingsService = new SettingsService(
    database,
    resources.signingKey
  );

  router.get("/settings/general", async (req, res) => {
    return success(
      res,
      await settingsService.list(accessToken(req))
    );
  });

  router.put("/settings/general", async (req, res) => {
    return success(
      res,
      await settingsService.save(
        accessToken(req),
        req.body,
        res.locals.requestId
      )
    );
  });

  const administration = new AdministrationService(
    database,
    resources.signingKey
  );

  router.get("/audit-logs", async (req, res) => {
    return success(
      res,
      await administration.auditLogs(
        accessToken(req),
        req.query
      )
    );
  });

  const management = new ManagementService(
    database,
    resources.signingKey
  );

  function writeOperation(operation: Operation) {
    return async (req: Request, res: Response) => {
      const result = await management.execute(
        accessToken(req),
        operation,
        req.body,
        req.params.id,
        res.locals.requestId
      );

      if (operation.endsWith(".create")) {
        res.status(201);
      }

      return success(res, result);
    };
  }

  router.patch(
    "/company",
    writeOperation("company.update")
  );

  router.post(
    "/brands",
    writeOperation("brands.create")
  );

  router.patch(
    "/brands/:id",
    writeOperation("brands.update")
  );

  router.post(
    "/branches",
    writeOperation("branches.create")
  );

  router.patch(
    "/branches/:id",
    writeOperation("branches.update")
  );

  for (const resource of [
    "users", "roles", "permissions"
  ] as const) {
    router.get(`/${resource}`, async (req, res) => {
      return success(
        res,
        await management.directory(
          accessToken(req),
          resource,
          req.query
        )
      );
    });
  }

  router.use((
    error: unknown,
    _req: Request,
    res: Response,
    next: NextFunction
  ) => {
    if (error instanceof AuthenticationError) {
      return failure(
        res, 401, "AUTHENTICATION_FAILED",
        "Authentication failed."
      );
    }

    if (error instanceof AuthorizationError) {
      return failure(
        res, error.status, error.code,
        error.status === 401
          ? "Authentication required."
          : "Access denied."
      );
    }

    if (error instanceof ManagementError) {
      return failure(
        res,
        error.status,
        error.code,
        "The management request could not be completed."
      );
    }

    if (error instanceof ZodError) {
      return failure(
        res, 400, "INVALID_INPUT",
        "Invalid request parameters."
      );
    }

    next(error);
  });

  return router;
}

