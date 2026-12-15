import type { Pool } from "pg";
import { z } from "zod";

import {
  AuthorizationService
} from "../access/authorization.js";

import {
  enterpriseResources
} from "./enterprise-resources.js";

export class EnterpriseError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string
  ) {
    super(message);
  }
}

const querySchema = z.object({
  page: z.coerce.number().int().min(1).max(1000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
  branchId: z.string().uuid().optional()
}).strict();

export function getEnterpriseResource(name: string) {
  if (!Object.prototype.hasOwnProperty.call(
    enterpriseResources, name
  )) {
    throw new EnterpriseError(
      404,
      "RESOURCE_NOT_FOUND",
      "Resource not found."
    );
  }

  return enterpriseResources[
    name as keyof typeof enterpriseResources
  ];
}

export function parseEnterpriseQuery(rawQuery: unknown) {
  const parsed = querySchema.safeParse(rawQuery);

  if (!parsed.success) {
    throw new EnterpriseError(
      400,
      "INVALID_QUERY",
      "Invalid resource query."
    );
  }

  return parsed.data;
}

export interface EnterpriseScope {
  companyId: string;
  companyWide: boolean;
  branchIds: readonly string[];
}

export function validateEnterpriseScope(
  resourceScope: "COMPANY" | "BRANCH",
  scope: EnterpriseScope,
  branchId?: string
) {
  if (resourceScope === "COMPANY") {
    if (!scope.companyWide) {
      throw new EnterpriseError(
        403,
        "FORBIDDEN",
        "Company access required."
      );
    }

    if (branchId !== undefined) {
      throw new EnterpriseError(
        400,
        "INVALID_QUERY",
        "Branch filter not supported."
      );
    }

    return;
  }

  if (!branchId) {
    throw new EnterpriseError(
      400,
      "BRANCH_REQUIRED",
      "Select a branch."
    );
  }

  if (
    !scope.companyWide &&
    !scope.branchIds.includes(branchId)
  ) {
    throw new EnterpriseError(
      403,
      "FORBIDDEN",
      "Branch access denied."
    );
  }
}

export function buildEnterpriseQuery(
  name: string,
  scope: EnterpriseScope,
  rawQuery: unknown
) {
  const resource = getEnterpriseResource(name);
  const query = parseEnterpriseQuery(rawQuery);

  validateEnterpriseScope(
    resource.scope,
    scope,
    query.branchId
  );

  // Cross-branch distribution records require company-wide
  // distribution permission in the restricted foundation.
  if (
    (
      name === "distribution-requests" ||
      name === "distribution-request-lines"
    ) &&
    !scope.companyWide
  ) {
    throw new EnterpriseError(
      403,
      "FORBIDDEN",
      "Company-wide distribution access required."
    );
  }

  const values: unknown[] = [scope.companyId];

  let where = "company_id = $1";

  if (resource.scope === "BRANCH") {
    values.push(query.branchId);
    where += " AND branch_id = $2";
  }

  values.push(query.limit + 1);
  const limitParameter = values.length;

  values.push((query.page - 1) * query.limit);
  const offsetParameter = values.length;

  const sql = `
    SELECT ${resource.fields}
    FROM ${resource.table}
    WHERE ${where}
    ORDER BY id
    LIMIT $${limitParameter}
    OFFSET $${offsetParameter}
  `;

  return {
    sql,
    values,
    page: query.page,
    limit: query.limit
  };
}

export class EnterpriseOperationsService {
  private readonly authorization: AuthorizationService;

  constructor(
    private readonly db: Pool,
    signingKey: Uint8Array
  ) {
    this.authorization = new AuthorizationService(
      db,
      signingKey
    );
  }

  async list(
    token: string,
    name: string,
    rawQuery: unknown
  ) {
    const resource = getEnterpriseResource(name);

    const authorized = await this.authorization.authorize(
      token,
      resource.permission
    );

    const query = buildEnterpriseQuery(
      name,
      authorized.scope,
      rawQuery
    );

    const result = await this.db.query(
      query.sql,
      query.values
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
      operationalWritesEnabled: false,
      externalPmsIntegrationEnabled: false,
      productionFinalizationEnabled: false,
      folioPostingEnabled: false
    };
  }
}
