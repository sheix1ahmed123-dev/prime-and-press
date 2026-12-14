import { z } from "zod";
import type { Pool } from "pg";

import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";

import {
  CatalogWriteError
} from "./catalog-write.service.js";

const uuid = z.string().uuid();

const delta = z.string()
  .regex(/^-?(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/)
  .refine(v => /[1-9]/.test(v));

export const stockDraftSchema = z.object({
  branch_id: uuid,
  location_id: uuid,
  adjustment_type: z.enum([
    "OPENING","CORRECTION","WASTAGE","STOCK_COUNT"
  ]),
  reason: z.string().trim().min(5).max(500),
  lines: z.array(
    z.object({
      ingredient_id: uuid,
      quantity_delta: delta
    }).strict()
  ).min(1).max(100)
}).strict().superRefine((value,ctx) => {
  const ids = new Set<string>();

  for (const [index,line] of value.lines.entries()) {
    if (ids.has(line.ingredient_id)) {
      ctx.addIssue({
        code: "custom",
        path: ["lines",index,"ingredient_id"],
        message: "Duplicate ingredient"
      });
    }

    ids.add(line.ingredient_id);

    if (
      value.adjustment_type === "OPENING" &&
      line.quantity_delta.startsWith("-")
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["lines",index,"quantity_delta"],
        message: "Opening quantity must be positive"
      });
    }

    if (
      value.adjustment_type === "WASTAGE" &&
      !line.quantity_delta.startsWith("-")
    ) {
      ctx.addIssue({
        code: "custom",
        path: ["lines",index,"quantity_delta"],
        message: "Wastage quantity must be negative"
      });
    }
  }
});

export class StockDraftService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async create(
    token: string,
    body: unknown,
    requestId?: string
  ) {
    const input = stockDraftSchema.parse(body);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const access = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      ).authorize(token,"inventory.catalog.write");

      if (!access.scope.companyWide) {
        throw new AuthorizationError(
          403,"PERMISSION_DENIED"
        );
      }

      const company = access.scope.companyId;

      const location = await client.query(
        `SELECT l.id
         FROM inventory.stock_locations l
         JOIN organization.branches b
           ON b.company_id = l.company_id
          AND b.id = l.branch_id
         WHERE l.company_id = $1
           AND l.branch_id = $2
           AND l.id = $3
           AND l.status = 'ACTIVE'
           AND b.status = 'ACTIVE'`,
        [company,input.branch_id,input.location_id]
      );

      if (!location.rows[0]) {
        throw new CatalogWriteError(
          400,"INVALID_STOCK_LOCATION"
        );
      }

      const ingredientIds = input.lines.map(
        line => line.ingredient_id
      );

      const valid = await client.query(
        `SELECT id
         FROM inventory.ingredients
         WHERE company_id = $1
           AND id = ANY($2::uuid[])
           AND status = 'ACTIVE'`,
        [company,ingredientIds]
      );

      if (valid.rows.length !== ingredientIds.length) {
        throw new CatalogWriteError(
          400,"INVALID_STOCK_INGREDIENT"
        );
      }

      const header = await client.query(
        `INSERT INTO inventory.stock_adjustments (
           company_id,branch_id,location_id,
           adjustment_type,reason,created_by
         )
         VALUES ($1,$2,$3,$4,$5,$6)
         RETURNING id,branch_id,location_id,
                   adjustment_type,reason,status,version`,
        [
          company,input.branch_id,input.location_id,
          input.adjustment_type,input.reason,
          access.userId
        ]
      );

      const adjustment = header.rows[0];

      const lines = await client.query(
        `INSERT INTO inventory.stock_adjustment_lines (
           company_id,adjustment_id,ingredient_id,
           quantity_delta,unit_cost
         )
         SELECT
           $1,$2,x.ingredient_id,x.quantity_delta,
           COALESCE(b.average_unit_cost,0)
         FROM jsonb_to_recordset($3::jsonb)
           AS x(
             ingredient_id uuid,
             quantity_delta numeric
           )
         LEFT JOIN inventory.stock_balances b
           ON b.company_id = $1
          AND b.branch_id = $4
          AND b.location_id = $5
          AND b.ingredient_id = x.ingredient_id
         RETURNING id,ingredient_id,
                   quantity_delta::text,unit_cost::text`,
        [
          company,adjustment.id,
          JSON.stringify(input.lines),
          input.branch_id,input.location_id
        ]
      );

      if (lines.rowCount !== input.lines.length) {
        throw new CatalogWriteError(
          409,"ADJUSTMENT_LINE_CONFLICT"
        );
      }

      const result = {
        ...adjustment,
        lines: lines.rows,
        posting_enabled: false,
        cost_status: "PROVISIONAL"
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,after_data
         )
         VALUES (
           $1,$2,'STAFF',
           'inventory.adjustment.draft.create',
           'inventory.stock_adjustments',
           $3,$4,'SUCCESS',$5::jsonb
         )`,
        [
          company,access.userId,adjustment.id,
          requestId ?? null,
          JSON.stringify(result)
        ]
      );

      await client.query("COMMIT");

      return result;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as {code?:string}).code;

      if (["23505","40001","40P01"].includes(code ?? "")) {
        throw new CatalogWriteError(
          409,"STOCK_DRAFT_CONFLICT"
        );
      }

      if (["23503","23514","22003"].includes(code ?? "")) {
        throw new CatalogWriteError(
          400,"INVALID_STOCK_DRAFT"
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}