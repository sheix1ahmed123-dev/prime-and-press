import type { Pool } from "pg";
import { AuthorizationService, AuthorizationError }
  from "../access/authorization.js";

import {
  companyUpdateSchema,
  brandCreateSchema,
  brandUpdateSchema,
  branchCreateSchema,
  branchUpdateSchema,
  organizationIdSchema,
  paginationSchema
} from "./organization.schemas.js";

export class ManagementError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string
  ) {
    super(code);
  }
}

export type Operation =
  | "company.update"
  | "brands.create"
  | "brands.update"
  | "branches.create"
  | "branches.update";

export class ManagementService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async execute(
    token: string,
    operation: Operation,
    input: unknown,
    resourceId?: unknown,
    requestId?: string
  ) {
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const authorization = new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      );

      const grant = await authorization.authorize(
        token,
        `organization.${operation}`
      );

      if (!grant.scope.companyWide) {
        throw new AuthorizationError(
          403,
          "COMPANY_SCOPE_REQUIRED"
        );
      }

      const companyId = grant.scope.companyId;
      const actorId = grant.userId;

      let sql: string;
      let values: unknown[];
      let table: string;
      let id: string | undefined;
      let before: unknown = null;

      switch (operation) {
        case "company.update": {
          const data = companyUpdateSchema.parse(input);

          table = "companies";
          id = companyId;

          sql = `
            UPDATE organization.companies
            SET name = $2,
                legal_name = $3,
                version = version + 1,
                updated_at = CURRENT_TIMESTAMP
            WHERE id = $1
              AND version = $4
              AND status = 'ACTIVE'
            RETURNING id, name, legal_name,
                      code, status, version
          `;

          values = [
            companyId,
            data.name,
            data.legalName,
            data.version
          ];
          break;
        }

        case "brands.create": {
          const data = brandCreateSchema.parse(input);

          table = "brands";

          sql = `
            INSERT INTO organization.brands (
              company_id, name, code, created_by
            )
            VALUES ($1, $2, $3, $4)
            RETURNING id, name, code, status, version
          `;

          values = [
            companyId,
            data.name,
            data.code,
            actorId
          ];
          break;
        }

        case "brands.update": {
          const data = brandUpdateSchema.parse(input);

          table = "brands";
          id = organizationIdSchema.parse(resourceId);

          sql = `
            UPDATE organization.brands
            SET name = $3,
                version = version + 1,
                updated_at = CURRENT_TIMESTAMP
            WHERE company_id = $1
              AND id = $2
              AND version = $4
              AND status = 'ACTIVE'
            RETURNING id, name, code, status, version
          `;

          values = [
            companyId,
            id,
            data.name,
            data.version
          ];
          break;
        }

        case "branches.create": {
          const data = branchCreateSchema.parse(input);

          table = "branches";

          sql = `
            INSERT INTO organization.branches (
              company_id, brand_id, code, name,
              address, city, country_code, timezone,
              currency_code, business_day_cutoff,
              created_by
            )
            SELECT
              $1, b.id, $3, $4,
              $5, $6, $7, $8,
              $9, $10::time, $11
            FROM organization.brands b
            WHERE b.company_id = $1
              AND b.id = $2
              AND b.status = 'ACTIVE'
            RETURNING id, brand_id, name, code,
                      address, city, country_code,
                      timezone, currency_code,
                      business_day_cutoff,
                      status, version
          `;

          values = [
            companyId,
            data.brandId,
            data.code,
            data.name,
            data.address,
            data.city,
            data.countryCode,
            data.timezone,
            data.currencyCode,
            data.businessDayCutoff,
            actorId
          ];
          break;
        }

        case "branches.update": {
          const data = branchUpdateSchema.parse(input);

          table = "branches";
          id = organizationIdSchema.parse(resourceId);

          sql = `
            UPDATE organization.branches
            SET name = $3,
                address = $4,
                city = $5,
                timezone = $6,
                business_day_cutoff = $7::time,
                version = version + 1,
                updated_at = CURRENT_TIMESTAMP
            WHERE company_id = $1
              AND id = $2
              AND version = $8
              AND status = 'ACTIVE'
            RETURNING id, brand_id, name, code,
                      address, city, country_code,
                      timezone, currency_code,
                      business_day_cutoff,
                      status, version
          `;

          values = [
            companyId,
            id,
            data.name,
            data.address,
            data.city,
            data.timezone,
            data.businessDayCutoff,
            data.version
          ];
          break;
        }
      }

      if (id) {
        const previousSql = {
          companies: `
            SELECT id, name, legal_name,
                   code, status, version
            FROM organization.companies
            WHERE id = $1 AND id = $2
          `,
          brands: `
            SELECT id, name, code, status, version
            FROM organization.brands
            WHERE company_id = $1 AND id = $2
          `,
          branches: `
            SELECT id, brand_id, name, code,
                   address, city, country_code,
                   timezone, currency_code,
                   business_day_cutoff,
                   status, version
            FROM organization.branches
            WHERE company_id = $1 AND id = $2
          `
        }[table];

        if (!previousSql) {
          throw new Error("Invalid resource");
        }

        const previous = await client.query(
          previousSql,
          [companyId, id]
        );

        if (!previous.rows[0]) {
          throw new ManagementError(
            404,
            "RESOURCE_NOT_FOUND"
          );
        }

        before = previous.rows[0];
      }

      const result = await client.query(sql, values);
      const record = result.rows[0];

      if (!record) {
        throw new ManagementError(
          409,
          "RESOURCE_CONFLICT"
        );
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id, branch_id, actor_user_id,
           actor_type, action, resource_type,
           resource_id, request_id, result,
           before_data, after_data
         )
         VALUES (
           $1, $2, $3, 'STAFF', $4, $5,
           $6, $7, 'SUCCESS',
           $8::jsonb, $9::jsonb
         )`,
        [
          companyId,
          table === "branches" ? record.id : null,
          actorId,
          `organization.${operation}`,
          table,
          record.id,
          requestId?.slice(0, 128) ?? null,
          before ? JSON.stringify(before) : null,
          JSON.stringify(record)
        ]
      );

      await client.query("COMMIT");

      return record;
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});

      const code = (error as { code?: string }).code;

      if (
        code === "23505" ||
        code === "40001" ||
        code === "40P01"
      ) {
        throw new ManagementError(
          409,
          "RESOURCE_CONFLICT"
        );
      }

      if (code === "23503" || code === "23514") {
        throw new ManagementError(
          400,
          "INVALID_REFERENCE"
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }

  async directory(
    token: string,
    resource: "users" | "roles" | "permissions",
    pagination: unknown
  ) {
    const authorization = new AuthorizationService(
      this.db,
      this.signingKey
    );

    const grant = await authorization.authorize(
      token,
      `staff.${resource}.read`
    );

    if (!grant.scope.companyWide) {
      throw new AuthorizationError(
        403,
        "COMPANY_SCOPE_REQUIRED"
      );
    }

    const { limit, offset } =
      paginationSchema.parse(pagination);

    const queries = {
      users: `
        SELECT id, display_name, email, phone,
               status, version, created_at
        FROM identity.users
        WHERE company_id = $1
        ORDER BY display_name, id
        LIMIT $2 OFFSET $3
      `,
      roles: `
        SELECT id, code, name, identity_domain,
               is_system, is_privileged,
               status, version
        FROM access.roles
        WHERE company_id = $1
        ORDER BY name, id
        LIMIT $2 OFFSET $3
      `,
      permissions: `
        SELECT id, code, name, module_code,
               is_sensitive, requires_approval,
               status
        FROM access.permissions
        WHERE identity_domain = 'STAFF'
        ORDER BY code, id
        LIMIT $1 OFFSET $2
      `
    };

    const values = resource === "permissions"
      ? [limit + 1, offset]
      : [grant.scope.companyId, limit + 1, offset];

    const result = await this.db.query(
      queries[resource],
      values
    );

    return {
      items: result.rows.slice(0, limit),
      limit,
      offset,
      hasMore: result.rows.length > limit
    };
  }
}
