import { z } from "zod";
import type { Pool } from "pg";

import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";

import { CatalogWriteError } from "./catalog-write.service.js";

const uuid = z.string().uuid();

const decimal = z.string().regex(
  /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
);

const currency = z.string().regex(/^[A-Z]{3}$/);

export const workflowSchema = z.discriminatedUnion("operation", [
  z.object({
    operation: z.literal("branch-price"),
    branch_id: uuid,
    variant_id: uuid,
    currency_code: currency,
    amount_minor: z.string().regex(/^(0|[1-9][0-9]{0,17})$/),
    expected_price_id: uuid.nullable()
  }).strict(),

  z.object({
    operation: z.literal("supplier-price"),
    supplier_ingredient_id: uuid,
    currency_code: currency,
    unit_price: decimal,
    expected_price_id: uuid.nullable()
  }).strict(),

  z.object({
    operation: z.literal("unit-conversion"),
    from_unit_id: uuid,
    to_unit_id: uuid,
    factor: z.string()
      .regex(/^(0|[1-9][0-9]{0,9})(\.[0-9]{1,10})?$/)
      .refine(value => /[1-9]/.test(value))
  }).strict()
]);

export class CatalogWorkflowService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async execute(
    token: string,
    body: unknown,
    requestId?: string
  ) {
    const input = workflowSchema.parse(body);
    const client = await this.db.connect();

    try {
      await client.query("BEGIN ISOLATION LEVEL SERIALIZABLE");

      const permission =
        input.operation === "branch-price"
          ? "menu.catalog.write"
          : input.operation === "supplier-price"
            ? "suppliers.catalog.write"
            : "inventory.catalog.write";

      const access = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      ).authorize(token, permission);

      if (!access.scope.companyWide) {
        throw new AuthorizationError(403, "PERMISSION_DENIED");
      }

      const company = access.scope.companyId;

      let saved: Record<string, unknown>;
      let previous: Record<string, unknown> | null = null;

      if (input.operation === "unit-conversion") {
        if (input.from_unit_id === input.to_unit_id) {
          throw new CatalogWriteError(400, "INVALID_CONVERSION");
        }

        const compatible = await client.query(
          `SELECT a.id
           FROM inventory.units a
           JOIN inventory.units b
             ON b.company_id = a.company_id
            AND b.dimension = a.dimension
           WHERE a.company_id = $1
             AND a.id = $2 AND b.id = $3
             AND a.status = 'ACTIVE'
             AND b.status = 'ACTIVE'`,
          [company, input.from_unit_id, input.to_unit_id]
        );

        if (!compatible.rows[0]) {
          throw new CatalogWriteError(400, "INCOMPATIBLE_UNITS");
        }

        const result = await client.query(
          `INSERT INTO inventory.unit_conversions (
             company_id,from_unit_id,to_unit_id,factor
           )
           VALUES ($1,$2,$3,$4::numeric)
           RETURNING id,from_unit_id,to_unit_id,factor::text`,
          [
            company,
            input.from_unit_id,
            input.to_unit_id,
            input.factor
          ]
        );

        saved = result.rows[0];

      } else {
        const branchPrice = input.operation === "branch-price";

        const table = branchPrice
          ? "menu.branch_prices"
          : "suppliers.price_history";

        const condition = branchPrice
          ? "branch_id = $2 AND variant_id = $3"
          : "supplier_ingredient_id = $2 AND currency_code = $3";

        const identity = branchPrice
          ? [company, input.branch_id, input.variant_id]
          : [
              company,
              input.supplier_ingredient_id,
              input.currency_code
            ];

        await client.query(
          `SELECT pg_advisory_xact_lock(
             hashtextextended($1,0)
           )`,
          [JSON.stringify([table,...identity])]
        );

        if (branchPrice) {
          const valid = await client.query(
            `SELECT b.id
             FROM organization.branches b
             JOIN menu.item_variants v
               ON v.company_id = b.company_id
             JOIN menu.items i
               ON i.company_id = v.company_id
              AND i.id = v.item_id
             WHERE b.company_id = $1
               AND b.id = $2
               AND v.id = $3
               AND b.currency_code = $4
               AND b.status = 'ACTIVE'
               AND v.status = 'ACTIVE'
               AND i.status = 'ACTIVE'`,
            [...identity,input.currency_code]
          );

          if (!valid.rows[0]) {
            throw new CatalogWriteError(400,"INVALID_PRICE_SCOPE");
          }
        } else {
          const valid = await client.query(
            `SELECT si.id
             FROM suppliers.ingredients si
             JOIN suppliers.suppliers s
               ON s.company_id = si.company_id
              AND s.id = si.supplier_id
             WHERE si.company_id = $1
               AND si.id = $2
               AND si.status = 'ACTIVE'
               AND s.status = 'ACTIVE'`,
            identity.slice(0,2)
          );

          if (!valid.rows[0]) {
            throw new CatalogWriteError(400,"INVALID_SUPPLIER_ITEM");
          }
        }

        const amountColumn = branchPrice
          ? "amount_minor"
          : "unit_price";

        const current = await client.query(
          `SELECT id,currency_code,${amountColumn}::text,
                  effective_from,effective_to
           FROM ${table}
           WHERE company_id = $1
             AND ${condition}
             AND effective_to IS NULL
           FOR UPDATE`,
          identity
        );

        previous = current.rows[0] ?? null;

        if ((previous?.id ?? null) !== input.expected_price_id) {
          throw new CatalogWriteError(409,"PRICE_VERSION_CONFLICT");
        }

        const clock = await client.query<{stamp:string}>(
          "SELECT clock_timestamp()::text AS stamp"
        );

        const timestamp = clock.rows[0]!.stamp;

        if (previous) {
          const closed = await client.query(
            `UPDATE ${table}
             SET effective_to = $3::timestamptz
             WHERE company_id = $1 AND id = $2
               AND effective_to IS NULL
               AND effective_from < $3::timestamptz`,
            [company,previous.id,timestamp]
          );

          if (closed.rowCount !== 1) {
            throw new CatalogWriteError(409,"PRICE_TIME_CONFLICT");
          }
        }

        const result = branchPrice
          ? await client.query(
              `INSERT INTO menu.branch_prices (
                 company_id,branch_id,variant_id,
                 currency_code,amount_minor,effective_from
               )
               VALUES ($1,$2,$3,$4,$5::bigint,$6::timestamptz)
               RETURNING id,branch_id,variant_id,currency_code,
                         amount_minor::text,effective_from,effective_to`,
              [
                ...identity,input.currency_code,
                input.amount_minor,timestamp
              ]
            )
          : await client.query(
              `INSERT INTO suppliers.price_history (
                 company_id,supplier_ingredient_id,
                 currency_code,unit_price,effective_from
               )
               VALUES ($1,$2,$3,$4::numeric,$5::timestamptz)
               RETURNING id,supplier_ingredient_id,currency_code,
                         unit_price::text,effective_from,effective_to`,
              [...identity,input.unit_price,timestamp]
            );

        saved = result.rows[0];
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,before_data,after_data
         )
         VALUES (
           $1,$2,'STAFF',$3,$4,$5,$6,
           'SUCCESS',$7::jsonb,$8::jsonb
         )`,
        [
          company,
          access.userId,
          "catalog.workflow." + input.operation,
          input.operation,
          saved.id,
          requestId ?? null,
          previous ? JSON.stringify(previous) : null,
          JSON.stringify(saved)
        ]
      );

      await client.query("COMMIT");
      return saved;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as {code?:string}).code;

      if (["23505","40001","23P01"].includes(code ?? "")) {
        throw new CatalogWriteError(409,"WORKFLOW_CONFLICT");
      }

      if (["23503","23514","22003"].includes(code ?? "")) {
        throw new CatalogWriteError(400,"INVALID_WORKFLOW_DATA");
      }

      throw error;
    } finally {
      client.release();
    }
  }
}