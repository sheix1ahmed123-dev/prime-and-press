import { z } from "zod";
import type { Pool } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "./selling.service.js";

export const sellingQuerySchema = z.object({
  branchId: z.string().uuid(),
  resource: z.enum(["orders", "tickets"]),
  stationId: z.string().uuid().optional(),
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
}).strict().refine(
  value => value.resource === "tickets" || !value.stationId,
  "Station filter is only supported for kitchen tickets",
);

export const sellingDetailSchema = z.object({
  branchId: z.string().uuid(),
  id: z.string().uuid(),
  resource: z.enum(["orders", "tickets"]),
}).strict();

export class SellingQueryService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  private async authorize(
    token: string,
    resource: "orders" | "tickets",
    branchId: string,
  ) {
    const permission = resource === "orders"
      ? "selling.pos.read"
      : "selling.kitchen.read";

    const auth = await new AuthorizationService(
      this.db, this.signingKey,
    ).authorize(token, permission);

    if (!auth.scope.companyWide &&
        !auth.scope.branchIds.includes(branchId)) {
      throw new SellingError(
        403,
        "BRANCH_ACCESS_DENIED",
        "Branch access denied",
      );
    }

    return auth.scope.companyId;
  }

  async list(token: string, raw: unknown) {
    const input = sellingQuerySchema.parse(raw);

    const companyId = await this.authorize(
      token, input.resource, input.branchId,
    );

    const params: unknown[] = [
      companyId,
      input.branchId,
      input.limit + 1,
      (input.page - 1) * input.limit,
    ];

    let sql: string;

    if (input.resource === "orders") {
      sql = `
        SELECT id,branch_id,order_number,
               channel,order_type,status,payment_status,
               session_id,shift_id,currency_code,
               business_date,subtotal_minor::text,
               created_at,version
        FROM selling.orders
        WHERE company_id = $1
          AND branch_id = $2
          AND status NOT IN ('COMPLETED','CANCELLED')
        ORDER BY created_at DESC,id DESC
        LIMIT $3 OFFSET $4
      `;
    } else {
      const stationFilter = input.stationId
        ? "AND station_id = $5"
        : "";

      if (input.stationId) {
        params.push(input.stationId);
      }

      sql = `
        SELECT id,branch_id,order_id,station_id,
               dispatch_id,status,created_at,
               updated_at,version
        FROM kitchen.tickets
        WHERE company_id = $1
          AND branch_id = $2
          AND status IN ('QUEUED','PREPARING','READY','SERVED')
          ${stationFilter}
        ORDER BY created_at ASC,id ASC
        LIMIT $3 OFFSET $4
      `;
    }

    const result = await this.db.query(sql, params);

    return {
      items: result.rows.slice(0, input.limit),
      page: input.page,
      limit: input.limit,
      hasMore: result.rows.length > input.limit,
      settlementEnabled: false,
    };
  }

  async detail(token: string, raw: unknown) {
    const input = sellingDetailSchema.parse(raw);

    const companyId = await this.authorize(
      token, input.resource, input.branchId,
    );

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY",
      );

      const params = [
        companyId, input.branchId, input.id,
      ];

      const headerSql = input.resource === "orders"
        ? `SELECT id,branch_id,order_number,
                  channel,order_type,status,payment_status,
                  session_id,shift_id,currency_code,
                  subtotal_minor::text,created_at,version
           FROM selling.orders
           WHERE company_id = $1
             AND branch_id = $2 AND id = $3`
        : `SELECT id,branch_id,order_id,station_id,
                  dispatch_id,status,created_at,
                  updated_at,version
           FROM kitchen.tickets
           WHERE company_id = $1
             AND branch_id = $2 AND id = $3`;

      const header = await client.query(
        headerSql, params,
      );

      if (!header.rowCount) {
        throw new SellingError(
          404,
          "RESOURCE_NOT_FOUND",
          "Resource not found",
        );
      }

      const lineSql = input.resource === "orders"
        ? `SELECT id,variant_id,item_name,variant_name,
                  quantity::text,unit_price_minor::text,
                  subtotal_minor::text,instructions,
                  status,version
           FROM selling.order_items
           WHERE company_id = $1
             AND branch_id = $2 AND order_id = $3
           ORDER BY id LIMIT 101`
        : `SELECT id,order_item_id,quantity::text,
                  preparation_snapshot,status,version
           FROM kitchen.ticket_items
           WHERE company_id = $1
             AND branch_id = $2 AND ticket_id = $3
           ORDER BY id LIMIT 101`;

      const lines = await client.query(lineSql, params);

      if (lines.rows.length > 100) {
        throw new SellingError(
          409,
          "RESOURCE_LIMIT_EXCEEDED",
          "Resource exceeds supported line limit",
        );
      }

      await client.query("COMMIT");

      return {
        ...header.rows[0],
        items: lines.rows,
        settlementEnabled: false,
      };
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally {
      client.release();
    }
  }
}
