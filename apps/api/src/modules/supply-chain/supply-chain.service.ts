import type { Pool } from "pg";
import { z } from "zod";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "../selling/selling.service.js";
import {
  supplyResources,
  type SupplyResource,
  type SupplyResourceDefinition,
} from "./supply-resources.js";

export const supplyQuerySchema = z.object({
  page: z.coerce.number().int().min(1).max(1000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
  branchId: z.string().uuid().optional(),
}).strict();

export function parseSupplyResource(
  resource: string,
): SupplyResource {
  if (!Object.prototype.hasOwnProperty.call(
    supplyResources, resource,
  )) {
    throw new SellingError(
      404,
      "UNKNOWN_SUPPLY_RESOURCE",
      "Unknown supply chain resource",
    );
  }

  return resource as SupplyResource;
}

export class SupplyChainService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  async list(
    token: string,
    rawResource: string,
    rawQuery: unknown,
  ) {
    const resource = parseSupplyResource(rawResource);
    const query = supplyQuerySchema.parse(rawQuery);

    const definition: SupplyResourceDefinition =
      supplyResources[resource];

    const authorization = await new AuthorizationService(
      this.db,
      this.signingKey,
    ).authorize(token, definition.permission);

    const scope = authorization.scope;
    const values: unknown[] = [scope.companyId];

    let where = "company_id=$1";

    if (definition.scope === "BRANCH") {
      if (!query.branchId) {
        throw new SellingError(
          400,
          "BRANCH_REQUIRED",
          "Branch selection is required",
        );
      }

      if (
        !scope.companyWide &&
        !scope.branchIds.includes(query.branchId)
      ) {
        throw new SellingError(
          403,
          "BRANCH_FORBIDDEN",
          "Branch access denied",
        );
      }

      values.push(query.branchId);
      where += " AND branch_id=$2";
    } else {
      if (!scope.companyWide) {
        throw new SellingError(
          403,
          "COMPANY_SCOPE_REQUIRED",
          "Company-wide access is required",
        );
      }

      if (query.branchId) {
        throw new SellingError(
          400,
          "UNSUPPORTED_BRANCH_FILTER",
          "Branch filter is not supported",
        );
      }
    }

    values.push(query.limit + 1);
    const limitIndex = values.length;

    values.push((query.page - 1) * query.limit);
    const offsetIndex = values.length;

    const result = await this.db.query(
      `SELECT ${definition.fields}
       FROM ${definition.table}
       WHERE ${where}
       ORDER BY id
       LIMIT $${limitIndex}
       OFFSET $${offsetIndex}`,
      values,
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
      dataAvailability: result.rows.length
        ? "RECORDS_AVAILABLE"
        : "NO_RECORDS",
      stockPostingEnabled: false,
      transferPostingEnabled: false,
      financialPostingEnabled: false,
      settlementEnabled: false,
    };
  }
}
