import type { Pool } from "pg";
import { z } from "zod";
import { AuthorizationService } from "../access/authorization.js";
import { channelResources } from "./channel-resources.js";

export class ChannelError extends Error {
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

export function getResource(name: string) {
  if (!Object.prototype.hasOwnProperty.call(channelResources, name)) {
    throw new ChannelError(404, "RESOURCE_NOT_FOUND", "Resource not found.");
  }

  return channelResources[name as keyof typeof channelResources];
}

export function parseChannelQuery(query: unknown) {
  const result = querySchema.safeParse(query);

  if (!result.success) {
    throw new ChannelError(400, "INVALID_QUERY", "Invalid resource query.");
  }

  return result.data;
}

export function validateChannelScope(
  resourceScope: string,
  scope: {
    companyId: string;
    companyWide: boolean;
    branchIds: readonly string[];
  },
  branchId?: string
) {
  if (resourceScope === "COMPANY") {
    if (!scope.companyWide) {
      throw new ChannelError(403, "FORBIDDEN", "Company access required.");
    }

    if (branchId) {
      throw new ChannelError(400, "INVALID_QUERY", "Branch filter not supported.");
    }

    return;
  }

  if (!branchId) {
    throw new ChannelError(400, "BRANCH_REQUIRED", "Select a branch.");
  }

  if (!scope.companyWide && !scope.branchIds.includes(branchId)) {
    throw new ChannelError(403, "FORBIDDEN", "Branch access denied.");
  }
}

export class CustomerChannelsService {
  private readonly authorization: AuthorizationService;

  constructor(
    private readonly db: Pool,
    signingKey: Uint8Array
  ) {
    this.authorization = new AuthorizationService(db, signingKey);
  }

  async list(token: string, name: string, rawQuery: unknown) {
    const resource = getResource(name);
    const query = parseChannelQuery(rawQuery);

    const authorized = await this.authorization.authorize(
      token,
      resource.permission
    );

    const scope = authorized.scope;

    validateChannelScope(resource.scope, scope, query.branchId);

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

    const result = await this.db.query(
      `SELECT ${resource.fields}
       FROM ${resource.table}
       WHERE ${where}
       ORDER BY id
       LIMIT $${limitParameter}
       OFFSET $${offsetParameter}`,
      values
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
      operationalWritesEnabled: false,
      publicOrderingEnabled: false
    };
  }
}
