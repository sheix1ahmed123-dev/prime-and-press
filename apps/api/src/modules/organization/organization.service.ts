import type { Pool } from "pg";
import {
  organizationIdSchema,
  paginationSchema
} from "./organization.schemas.js";

export interface OrganizationReadScope {
  companyId: string;
  companyWide: boolean;
  branchIds: readonly string[];
}

export class OrganizationService {
  constructor(private readonly db: Pool) {}

  private validateScope(scope: OrganizationReadScope) {
    const companyId = organizationIdSchema.parse(scope.companyId);

    if (typeof scope.companyWide !== "boolean") {
      throw new Error("Invalid organization scope");
    }

    const branchIds = scope.branchIds.map((id) =>
      organizationIdSchema.parse(id)
    );

    return {
      companyId,
      companyWide: scope.companyWide,
      branchIds
    };
  }

  async getCompany(scope: OrganizationReadScope) {
    const { companyId } = this.validateScope(scope);

    const result = await this.db.query(
      `SELECT id, name, legal_name, code,
              country_code, default_currency,
              status, version, updated_at
       FROM organization.companies
       WHERE id = $1
         AND status = 'ACTIVE'`,
      [companyId]
    );

    return result.rows[0] ?? null;
  }

  async listBrands(
    scope: OrganizationReadScope,
    pagination: unknown = {}
  ) {
    const { companyId, companyWide, branchIds } =
      this.validateScope(scope);

    const { limit, offset } = paginationSchema.parse(pagination);

    const result = await this.db.query(
      `SELECT b.id, b.name, b.code,
              b.status, b.version, b.updated_at
       FROM organization.brands b
       WHERE b.company_id = $1
         AND (
           $2::boolean
           OR (
             b.status = 'ACTIVE'
             AND EXISTS (
               SELECT 1
               FROM organization.branches br
               WHERE br.company_id = b.company_id
                 AND br.brand_id = b.id
                 AND br.id = ANY($3::uuid[])
                 AND br.status = 'ACTIVE'
             )
           )
         )
       ORDER BY b.name, b.id
       LIMIT $4 OFFSET $5`,
      [companyId, companyWide, branchIds, limit + 1, offset]
    );

    return {
      items: result.rows.slice(0, limit),
      limit,
      offset,
      hasMore: result.rows.length > limit
    };
  }

  async listBranches(
    scope: OrganizationReadScope,
    pagination: unknown = {}
  ) {
    const { companyId, companyWide, branchIds } =
      this.validateScope(scope);

    const { limit, offset } = paginationSchema.parse(pagination);

    const result = await this.db.query(
      `SELECT br.id, br.brand_id, br.name, br.code,
              br.address, br.city, br.country_code,
              br.timezone, br.currency_code,
              br.business_day_cutoff,
              br.status, br.version, br.updated_at
       FROM organization.branches br
       JOIN organization.brands b
         ON b.company_id = br.company_id
        AND b.id = br.brand_id
       WHERE br.company_id = $1
         AND (
           $2::boolean
           OR (
             br.id = ANY($3::uuid[])
             AND br.status = 'ACTIVE'
             AND b.status = 'ACTIVE'
           )
         )
       ORDER BY br.name, br.id
       LIMIT $4 OFFSET $5`,
      [companyId, companyWide, branchIds, limit + 1, offset]
    );

    return {
      items: result.rows.slice(0, limit),
      limit,
      offset,
      hasMore: result.rows.length > limit
    };
  }
}
