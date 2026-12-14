import type { Pool, PoolClient } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import {
  sellingDefinitions,
  sellingUpdateSchema,
  type SellingResource,
} from "./selling.schemas.js";

export class SellingError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string,
    message: string,
  ) {
    super(message);
  }
}

export class SellingService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  private checkBranch(
    scope: {
      companyWide: boolean;
      branchIds: readonly string[];
    },
    branchId: string,
  ) {
    if (!scope.companyWide &&
        !scope.branchIds.includes(branchId)) {
      throw new SellingError(
        403, "BRANCH_ACCESS_DENIED", "Branch access denied",
      );
    }
  }

  async list(
    token: string,
    resource: SellingResource,
    query: {
      branchId: string;
      page: number;
      limit: number;
    },
  ) {
    const definition = sellingDefinitions[resource];

    const authorization =
      await new AuthorizationService(
        this.db, this.signingKey,
      ).authorize(
        token, `selling.${definition.permission}.read`,
      );

    this.checkBranch(
      authorization.scope, query.branchId,
    );

    const result = await this.db.query(
      `SELECT ${definition.fields}
       FROM ${definition.table}
       WHERE company_id = $1 AND branch_id = $2
       ORDER BY id
       LIMIT $3 OFFSET $4`,
      [
        authorization.scope.companyId,
        query.branchId,
        query.limit + 1,
        (query.page - 1) * query.limit,
      ],
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
    };
  }

  private async validateReferences(
    client: PoolClient,
    resource: SellingResource,
    companyId: string,
    branchId: string,
    values: Record<string, unknown>,
  ) {
    const branch = await client.query(
      `SELECT id
       FROM organization.branches
       WHERE company_id = $1 AND id = $2
         AND status = 'ACTIVE'`,
      [companyId, branchId],
    );

    if (!branch.rowCount) {
      throw new SellingError(
        400, "INVALID_BRANCH", "Active branch required",
      );
    }

    if (resource === "tables" && values.floor_id) {
      const floor = await client.query(
        `SELECT id FROM dining.floors
         WHERE company_id = $1 AND branch_id = $2
           AND id = $3 AND status = 'ACTIVE'`,
        [companyId, branchId, values.floor_id],
      );

      if (!floor.rowCount) {
        throw new SellingError(
          400, "INVALID_FLOOR", "Active floor required",
        );
      }
    }

    if (resource === "station-routes") {
      const station = await client.query(
        `SELECT id FROM kitchen.stations
         WHERE company_id = $1 AND branch_id = $2
           AND id = $3 AND status = 'ACTIVE'`,
        [companyId, branchId, values.station_id],
      );

      if (!station.rowCount) {
        throw new SellingError(
          400, "INVALID_STATION", "Active station required",
        );
      }

      const targetTable = values.item_id
        ? "menu.items"
        : "menu.categories";

      const targetId = values.item_id ?? values.category_id;

      const target = await client.query(
        `SELECT id FROM ${targetTable}
         WHERE company_id = $1 AND id = $2
           AND status = 'ACTIVE'`,
        [companyId, targetId],
      );

      if (!target.rowCount) {
        throw new SellingError(
          400, "INVALID_ROUTING_TARGET",
          "Active menu routing target required",
        );
      }
    }
  }

  async save(
    token: string,
    resource: SellingResource,
    body: unknown,
    requestId?: string,
    id?: string,
  ) {
    const definition = sellingDefinitions[resource];

    if (id && !definition.update) {
      throw new SellingError(
        405, "UPDATE_DISABLED",
        "This resource cannot be edited",
      );
    }

    const envelope = id
      ? sellingUpdateSchema.parse(body)
      : null;

    const values = (
      envelope
        ? definition.update!.parse(envelope.changes)
        : definition.create.parse(body)
    ) as Record<string, unknown>;

    if (!Object.keys(values).length) {
      throw new SellingError(
        400, "EMPTY_CHANGES", "No changes supplied",
      );
    }

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const authorization =
        await new AuthorizationService(
          client as unknown as Pool,
          this.signingKey,
        ).authorize(
          token, `selling.${definition.permission}.write`,
        );

      const companyId = authorization.scope.companyId;

      let before: Record<string, unknown> | null = null;
      let branchId: string;
      let result;

      if (id && envelope) {
        const existing = await client.query(
          `SELECT ${definition.fields}
           FROM ${definition.table}
           WHERE company_id = $1 AND id = $2
           FOR UPDATE`,
          [companyId, id],
        );

        before = existing.rows[0] ?? null;

        if (!before) {
          throw new SellingError(
            404, "NOT_FOUND", "Record not found",
          );
        }

        branchId = String(before.branch_id);

        this.checkBranch(
          authorization.scope, branchId,
        );

        if (Number(before.version) !== envelope.version) {
          throw new SellingError(
            409, "VERSION_CONFLICT",
            "Record changed. Reload and try again.",
          );
        }

        await this.validateReferences(
          client, resource, companyId, branchId, values,
        );

        const keys = Object.keys(values);
        const assignments = keys.map(
          (key, index) => `${key} = $${index + 1}`,
        );

        result = await client.query(
          `UPDATE ${definition.table}
           SET ${assignments.join(",")},
               version = version + 1
           WHERE company_id = $${keys.length + 1}
             AND branch_id = $${keys.length + 2}
             AND id = $${keys.length + 3}
             AND version = $${keys.length + 4}
           RETURNING ${definition.fields}`,
          [
            ...keys.map(key => values[key]),
            companyId, branchId, id, envelope.version,
          ],
        );

        if (!result.rowCount) {
          throw new SellingError(
            409, "VERSION_CONFLICT", "Record changed",
          );
        }
      } else {
        branchId = String(values.branch_id);

        this.checkBranch(
          authorization.scope, branchId,
        );

        await this.validateReferences(
          client, resource, companyId, branchId, values,
        );

        const keys = ["company_id", ...Object.keys(values)];
        const parameters = [
          companyId, ...Object.values(values),
        ];

        result = await client.query(
          `INSERT INTO ${definition.table}
           (${keys.join(",")})
           VALUES (
             ${parameters.map((_, i) => `$${i + 1}`).join(",")}
           )
           RETURNING ${definition.fields}`,
          parameters,
        );
      }

      const record = result.rows[0];

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,before_data,after_data
         )
         VALUES (
           $1,$2,'STAFF',$3,$4,$5,$6,'SUCCESS',
           $7::jsonb,$8::jsonb
         )`,
        [
          companyId,
          authorization.userId,
          `selling.${resource}.${id ? "update" : "create"}`,
          definition.table,
          record.id,
          requestId ?? null,
          before ? JSON.stringify(before) : null,
          JSON.stringify(record),
        ],
      );

      await client.query("COMMIT");

      return record;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as { code?: string }).code;

      if (code === "23505" || code === "40001") {
        throw new SellingError(
          409, "CONFLICT", "Conflicting record or transaction",
        );
      }

      if (["23503", "23514", "23502", "22001", "22003"]
          .includes(code ?? "")) {
        throw new SellingError(
          400, "INVALID_RECORD", "Record validation failed",
        );
      }

      throw error;

    } finally {
      client.release();
    }
  }
}