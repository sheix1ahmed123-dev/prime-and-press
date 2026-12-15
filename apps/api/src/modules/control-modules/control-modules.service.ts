import type { Pool } from "pg";
import { z } from "zod";
import { AuthorizationService } from "../access/authorization.js";
import { controlResources } from "./control-resources.js";

export class ControlError extends Error {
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

export interface ControlScope {
  companyId: string;
  companyWide: boolean;
  branchIds: readonly string[];
}

export function getControlResource(name: string) {
  if (!Object.prototype.hasOwnProperty.call(
    controlResources, name
  )) {
    throw new ControlError(
      404, "RESOURCE_NOT_FOUND", "Resource not found."
    );
  }

  return controlResources[
    name as keyof typeof controlResources
  ];
}

export function parseControlQuery(raw: unknown) {
  const parsed = querySchema.safeParse(raw);

  if (!parsed.success) {
    throw new ControlError(
      400, "INVALID_QUERY", "Invalid resource query."
    );
  }

  return parsed.data;
}

export function validateControlScope(
  resourceScope: "COMPANY" | "BRANCH",
  scope: ControlScope,
  branchId?: string
) {
  if (resourceScope === "COMPANY") {
    if (!scope.companyWide) {
      throw new ControlError(
        403, "FORBIDDEN", "Company access required."
      );
    }

    if (branchId !== undefined) {
      throw new ControlError(
        400, "INVALID_QUERY", "Branch filter not supported."
      );
    }

    return;
  }

  if (!branchId) {
    throw new ControlError(
      400, "BRANCH_REQUIRED", "Select a branch."
    );
  }

  if (!scope.companyWide &&
      !scope.branchIds.includes(branchId)) {
    throw new ControlError(
      403, "FORBIDDEN", "Branch access denied."
    );
  }
}

export function buildControlQuery(
  name: string,
  scope: ControlScope,
  raw: unknown
) {
  const resource = getControlResource(name);
  const query = parseControlQuery(raw);

  validateControlScope(
    resource.scope, scope, query.branchId
  );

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

export class ControlModulesService {
  private readonly authorization: AuthorizationService;

  constructor(
    private readonly db: Pool,
    signingKey: Uint8Array
  ) {
    this.authorization = new AuthorizationService(
      db, signingKey
    );
  }

  async list(
    token: string,
    name: string,
    raw: unknown
  ) {
    const resource = getControlResource(name);

    const authorized = await this.authorization.authorize(
      token, resource.permission
    );

    const query = buildControlQuery(
      name, authorized.scope, raw
    );

    const result = await this.db.query(
      query.sql, query.values
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
      operationalWritesEnabled: false,
      surveySubmissionEnabled: false,
      complaintResolutionEnabled: false,
      correctiveActionClosureEnabled: false,
      maintenancePostingEnabled: false
    };
  }
}
