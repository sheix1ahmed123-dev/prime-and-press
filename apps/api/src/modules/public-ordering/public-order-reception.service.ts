import { randomUUID } from "node:crypto";
import type { Pool, PoolClient } from "pg";
import { z } from "zod";

import {
  AuthorizationService,
} from "../access/authorization.js";

import {
  SellingError,
} from "../selling/selling.service.js";

import {
  resolveOrderPrices,
} from "../selling/order-price-resolver.js";

const listSchema = z.object({
  branchId: z.string().uuid(),
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(50),
}).strict();

const detailSchema = z.object({
  branchId: z.string().uuid(),
  id: z.string().uuid(),
}).strict();

const decisionSchema = z.object({
  branchId: z.string().uuid(),
  id: z.string().uuid(),
  reason: z.string().trim().max(500).optional(),
}).strict();

type SigningKey =
  ConstructorParameters<typeof AuthorizationService>[1];

export class PublicOrderReceptionService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: SigningKey,
  ) {}

  private async authorize(
    client: Pool | PoolClient,
    token: string,
    permission: string,
    branchId: string,
  ) {
    const auth = await new AuthorizationService(
      client as unknown as Pool,
      this.signingKey,
    ).authorize(token, permission);

    if (
      !auth.scope.companyWide &&
      !auth.scope.branchIds.includes(branchId)
    ) {
      throw new SellingError(
        403,
        "BRANCH_ACCESS_DENIED",
        "Branch access denied",
      );
    }

    return auth;
  }

  async list(token: string, raw: unknown) {
    const input = listSchema.parse(raw);

    const auth = await this.authorize(
      this.db,
      token,
      "selling.pos.read",
      input.branchId,
    );

    const result = await this.db.query(
      `SELECT
         i.id,
         i.branch_id,
         i.status,
         i.order_type,
         i.table_id,
         (
           SELECT t.code
           FROM dining.tables t
           WHERE t.company_id = i.company_id
             AND t.branch_id = i.branch_id
             AND t.id = i.table_id
         ) AS table_code,
         (
           SELECT t.name
           FROM dining.tables t
           WHERE t.company_id = i.company_id
             AND t.branch_id = i.branch_id
             AND t.id = i.table_id
         ) AS table_name,
         i.currency_code,
         i.subtotal_minor::text,
         i.customer_name,
         i.customer_phone,
         i.notes AS customer_notes,
         i.selling_order_id,
         i.created_at,
         i.updated_at,
         count(li.id)::integer AS item_count
       FROM public_ordering.order_intake i
       LEFT JOIN public_ordering.order_intake_items li
         ON li.company_id = i.company_id
        AND li.branch_id = i.branch_id
        AND li.intake_id = i.id
       WHERE i.company_id = $1
         AND i.branch_id = $2
         AND i.status = 'PENDING'
       GROUP BY i.id
       ORDER BY i.created_at ASC, i.id ASC
       LIMIT $3 OFFSET $4`,
      [
        auth.scope.companyId,
        input.branchId,
        input.limit + 1,
        (input.page - 1) * input.limit,
      ],
    );

    return {
      items: result.rows.slice(0, input.limit),
      page: input.page,
      limit: input.limit,
      hasMore: result.rows.length > input.limit,
    };
  }

  async detail(token: string, raw: unknown) {
    const input = detailSchema.parse(raw);

    const auth = await this.authorize(
      this.db,
      token,
      "selling.pos.read",
      input.branchId,
    );

    const header = await this.db.query(
      `SELECT
         id,
         branch_id,
         status,
         order_type,
         currency_code,
         subtotal_minor::text,
         customer_name,
         customer_phone,
         notes AS customer_notes,
         selling_order_id,
         created_at,
         updated_at
       FROM public_ordering.order_intake
       WHERE company_id = $1
         AND branch_id = $2
         AND id = $3`,
      [
        auth.scope.companyId,
        input.branchId,
        input.id,
      ],
    );

    if (!header.rowCount) {
      throw new SellingError(
        404,
        "INCOMING_ORDER_NOT_FOUND",
        "Incoming customer order not found",
      );
    }

    const lines = await this.db.query(
      `SELECT
         id,
         variant_id,
         item_id AS menu_item_id,
         item_name,
         variant_name,
         quantity,
         unit_price_minor::text,
         line_subtotal_minor::text AS subtotal_minor,
         instructions
       FROM public_ordering.order_intake_items
       WHERE company_id = $1
         AND branch_id = $2
         AND intake_id = $3
       ORDER BY id`,
      [
        auth.scope.companyId,
        input.branchId,
        input.id,
      ],
    );

    return {
      ...header.rows[0],
      items: lines.rows,
    };
  }

  async accept(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = decisionSchema.parse(raw);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await this.authorize(
        client,
        token,
        "selling.orders.create",
        input.branchId,
      );

      const intakeResult = await client.query(
        `SELECT
           id,
           company_id,
           branch_id,
           status,
           order_type,
           table_id,
           currency_code,
           subtotal_minor,
           selling_order_id
         FROM public_ordering.order_intake
         WHERE company_id = $1
           AND branch_id = $2
           AND id = $3
         FOR UPDATE`,
        [
          auth.scope.companyId,
          input.branchId,
          input.id,
        ],
      );

      const intake = intakeResult.rows[0];

      if (!intake) {
        throw new SellingError(
          404,
          "INCOMING_ORDER_NOT_FOUND",
          "Incoming customer order not found",
        );
      }

      if (intake.status === "ACCEPTED" &&
          intake.selling_order_id) {
        await client.query("COMMIT");

        return {
          intakeId: intake.id,
          status: intake.status,
          orderId: intake.selling_order_id,
          duplicate: true,
        };
      }

      if (intake.status !== "PENDING") {
        throw new SellingError(
          409,
          "INCOMING_ORDER_ALREADY_DECIDED",
          "Incoming order has already been decided",
        );
      }

      const branchResult = await client.query(
        `SELECT
           currency_code,
           (
             (now() AT TIME ZONE timezone)
             - (business_day_cutoff - TIME '00:00')
           )::date::text AS business_date
         FROM organization.branches
         WHERE company_id = $1
           AND id = $2
           AND status = 'ACTIVE'`,
        [
          auth.scope.companyId,
          input.branchId,
        ],
      );

      const branch = branchResult.rows[0];

      if (!branch) {
        throw new SellingError(
          409,
          "BRANCH_UNAVAILABLE",
          "Active branch required",
        );
      }

      if (
        String(branch.currency_code).toUpperCase() !==
        String(intake.currency_code).toUpperCase()
      ) {
        throw new SellingError(
          409,
          "CURRENCY_CHANGED",
          "Branch currency changed",
        );
      }

      const intakeLines = await client.query(
        `SELECT
           id,
           variant_id,
           item_id,
           quantity,
           instructions
         FROM public_ordering.order_intake_items
         WHERE company_id = $1
           AND branch_id = $2
           AND intake_id = $3
         ORDER BY id`,
        [
          auth.scope.companyId,
          input.branchId,
          input.id,
        ],
      );

      if (!intakeLines.rowCount) {
        throw new SellingError(
          409,
          "INCOMING_ORDER_EMPTY",
          "Incoming order has no items",
        );
      }

      const requestedItems = intakeLines.rows.map(row => ({
        itemId: row.id,
        variantId: row.variant_id,
        quantity: Number(row.quantity),
        instructions: row.instructions ?? undefined,
      }));

      const pricing = await resolveOrderPrices(
        client,
        auth.scope.companyId,
        input.branchId,
        branch.currency_code,
        requestedItems,
      );

      if (
        BigInt(pricing.subtotalMinor) !==
        BigInt(intake.subtotal_minor)
      ) {
        throw new SellingError(
          409,
          "ORDER_PRICE_CHANGED",
          "Menu pricing changed after customer submission",
        );
      }

      const menuItemIds = [
        ...new Set(
          pricing.items.map(item => item.menuItemId),
        ),
      ];

      const requiredModifiers = await client.query(
        `SELECT g.id
         FROM menu.item_modifier_groups a
         JOIN menu.modifier_groups g
           ON g.company_id = a.company_id
          AND g.id = a.group_id
         WHERE a.company_id = $1
           AND a.item_id = ANY($2::uuid[])
           AND g.status = 'ACTIVE'
           AND g.min_selections > 0
         LIMIT 1`,
        [
          auth.scope.companyId,
          menuItemIds,
        ],
      );

      if (requiredModifiers.rowCount) {
        throw new SellingError(
          409,
          "MODIFIERS_REQUIRED",
          "Required modifier selection is not enabled yet",
        );
      }

      const variantIds = [
        ...new Set(
          pricing.items.map(item => item.variantId),
        ),
      ];

      const recipes = await client.query(
        `SELECT
           r.variant_id,
           v.id AS recipe_version_id
         FROM recipes.recipes r
         JOIN recipes.recipe_versions v
           ON v.company_id = r.company_id
          AND v.recipe_id = r.id
         WHERE r.company_id = $1
           AND r.variant_id = ANY($2::uuid[])
           AND r.status = 'ACTIVE'
           AND v.status = 'PUBLISHED'`,
        [
          auth.scope.companyId,
          variantIds,
        ],
      );

      const recipeMap = new Map<string, string>();

      for (const row of recipes.rows) {
        if (recipeMap.has(row.variant_id)) {
          throw new SellingError(
            409,
            "AMBIGUOUS_RECIPE",
            "Multiple published recipes found",
          );
        }

        recipeMap.set(
          row.variant_id,
          row.recipe_version_id,
        );
      }

      for (const item of pricing.items) {
        if (
          item.trackInventory &&
          !recipeMap.has(item.variantId)
        ) {
          throw new SellingError(
            409,
            "RECIPE_REQUIRED",
            "Published recipe required",
          );
        }
      }

      let diningSessionId: string | null = null;

      if (intake.order_type === "DINE_IN") {
        if (!intake.table_id) {
          throw new SellingError(
            409,
            "DINE_IN_TABLE_REQUIRED",
            "Dine-in order requires a table",
          );
        }

        const existingSession = await client.query(
          `SELECT s.id
           FROM dining.table_session_members m
           JOIN dining.table_sessions s
             ON s.company_id = m.company_id
            AND s.branch_id = m.branch_id
            AND s.id = m.session_id
           WHERE m.company_id = $1
             AND m.branch_id = $2
             AND m.table_id = $3
             AND m.released_at IS NULL
             AND s.status = 'OPEN'
           ORDER BY s.opened_at DESC
           LIMIT 1
           FOR UPDATE OF s`,
          [
            auth.scope.companyId,
            input.branchId,
            intake.table_id,
          ],
        );

        if (existingSession.rowCount) {
          diningSessionId = existingSession.rows[0].id;
        } else {
          diningSessionId = randomUUID();

          await client.query(
            `INSERT INTO dining.table_sessions (
               id,
               company_id,
               branch_id,
               opened_by,
               guest_count,
               status
             )
             VALUES ($1,$2,$3,$4,1,'OPEN')`,
            [
              diningSessionId,
              auth.scope.companyId,
              input.branchId,
              auth.userId,
            ],
          );

          await client.query(
            `INSERT INTO dining.table_session_members (
               company_id,
               branch_id,
               session_id,
               table_id
             )
             VALUES ($1,$2,$3,$4)`,
            [
              auth.scope.companyId,
              input.branchId,
              diningSessionId,
              intake.table_id,
            ],
          );
        }
      }

      const orderId = randomUUID();
      const orderNumber = orderId;
      const orderChannel =
        intake.order_type === "DINE_IN"
          ? "QR"
          : "ONLINE";

      const order = await client.query(
        `INSERT INTO selling.orders (
           id,
           company_id,
           branch_id,
           session_id,
           shift_id,
           created_by,
           order_number,
           channel,
           order_type,
           status,
           payment_status,
           currency_code,
           business_date,
           subtotal_minor,
           discount_minor,
           service_charge_minor,
           tax_minor,
           rounding_minor,
           total_minor
         )
         VALUES (
           $1,$2,$3,$4,NULL,$5,$6,
           $7,$8,
           'DRAFT','UNPAID',$9,$10,
           $11,0,0,0,0,$11
         )
         RETURNING
           id,
           branch_id,
           order_number,
           status,
           payment_status,
           version`,
        [
          orderId,
          auth.scope.companyId,
          input.branchId,
          diningSessionId,
          auth.userId,
          orderNumber,
          orderChannel,
          intake.order_type,
          branch.currency_code,
          branch.business_date,
          pricing.subtotalMinor,
        ],
      );

      const instructionMap = new Map(
        requestedItems.map(item => [
          item.itemId,
          item.instructions ?? null,
        ]),
      );
      for (const item of pricing.items) {
        await client.query(
          `INSERT INTO selling.order_items (
             id,
             company_id,
             branch_id,
             order_id,
             variant_id,
             recipe_version_id,
             item_name,
             variant_name,
             quantity,
             unit_price_minor,
             subtotal_minor,
             total_minor,
             instructions,
             status
           )
           VALUES (
             $1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,
             'DRAFT'
           )`,
          [
            randomUUID(),
            auth.scope.companyId,
            input.branchId,
            orderId,
            item.variantId,
            recipeMap.get(item.variantId) ?? null,
            item.itemName,
            item.variantName,
            item.quantity,
            item.unitPriceMinor,
            item.subtotalMinor,
            item.subtotalMinor,
            instructionMap.get(item.orderLineId) ?? null,
          ],
        );
      }

      const promoted = await client.query(
        `UPDATE public_ordering.order_intake
         SET status = 'ACCEPTED',
             selling_order_id = $4,
             updated_at = now()
         WHERE company_id = $1
           AND branch_id = $2
           AND id = $3
           AND status = 'PENDING'
         RETURNING id`,
        [
          auth.scope.companyId,
          input.branchId,
          input.id,
          orderId,
        ],
      );

      if (!promoted.rowCount) {
        throw new SellingError(
          409,
          "INCOMING_ORDER_CONFLICT",
          "Incoming order state changed",
        );
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           id,
           company_id,
           branch_id,
           actor_user_id,
           actor_type,
           action,
           resource_type,
           resource_id,
           request_id,
           result,
           metadata
         )
         VALUES (
           $1,$2,$3,$4,'STAFF',
           'public_ordering.accept',
           'public_ordering.order_intake',
           $5,$6,'SUCCESS',$7::jsonb
         )`,
        [
          randomUUID(),
          auth.scope.companyId,
          input.branchId,
          auth.userId,
          input.id,
          requestId ?? null,
          JSON.stringify({
            branchId: input.branchId,
            sellingOrderId: orderId,
            orderType: intake.order_type,
            channel: orderChannel,
            tableId: intake.table_id ?? null,
            diningSessionId,
          }),
        ],
      );

      await client.query("COMMIT");

      return {
        intakeId: input.id,
        status: "ACCEPTED",
        orderId: order.rows[0].id,
        orderNumber: order.rows[0].order_number,
        duplicate: false,
      };
    } catch (error) {
      await client.query("ROLLBACK").catch(() => undefined);

      const diagnostic = error as {
        message?: string;
        code?: string;
        detail?: string;
        constraint?: string;
        table?: string;
        column?: string;
        schema?: string;
        routine?: string;
      };

      console.error("ACCEPT_DATABASE_FAILURE", {
        message: diagnostic.message,
        code: diagnostic.code,
        detail: diagnostic.detail,
        constraint: diagnostic.constraint,
        schema: diagnostic.schema,
        table: diagnostic.table,
        column: diagnostic.column,
        routine: diagnostic.routine,
      });

      const code = diagnostic.code;

      if (
        code === "40001" ||
        code === "23505"
      ) {
        throw new SellingError(
          409,
          "INCOMING_ORDER_CONFLICT",
          "Incoming order was updated concurrently",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }

  async reject(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = decisionSchema.parse(raw);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await this.authorize(
        client,
        token,
        "selling.orders.create",
        input.branchId,
      );

      const result = await client.query(
        `UPDATE public_ordering.order_intake
         SET status = 'REJECTED',
             updated_at = now()
         WHERE company_id = $1
           AND branch_id = $2
           AND id = $3
           AND status = 'PENDING'
         RETURNING id,status`,
        [
          auth.scope.companyId,
          input.branchId,
          input.id,
        ],
      );

      if (!result.rowCount) {
        const existing = await client.query(
          `SELECT status
           FROM public_ordering.order_intake
           WHERE company_id = $1
             AND branch_id = $2
             AND id = $3`,
          [
            auth.scope.companyId,
            input.branchId,
            input.id,
          ],
        );

        if (!existing.rowCount) {
          throw new SellingError(
            404,
            "INCOMING_ORDER_NOT_FOUND",
            "Incoming customer order not found",
          );
        }

        throw new SellingError(
          409,
          "INCOMING_ORDER_ALREADY_DECIDED",
          "Incoming order has already been decided",
        );
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           id,
           company_id,
           branch_id,
           actor_user_id,
           actor_type,
           action,
           resource_type,
           resource_id,
           request_id,
           result,
           reason,
           metadata
         )
         VALUES (
           $1,$2,$3,$4,'STAFF',
           'public_ordering.reject',
           'public_ordering.order_intake',
           $5,$6,'SUCCESS',$7,$8::jsonb
         )`,
        [
          randomUUID(),
          auth.scope.companyId,
          input.branchId,
          auth.userId,
          input.id,
          requestId ?? null,
          input.reason ?? null,
          JSON.stringify({
            branchId: input.branchId,
          }),
        ],
      );

      await client.query("COMMIT");

      return {
        intakeId: input.id,
        status: "REJECTED",
      };
    } catch (error) {
      await client.query("ROLLBACK").catch(() => undefined);

      const diagnostic = error as {
        message?: string;
        code?: string;
        detail?: string;
        constraint?: string;
        table?: string;
        column?: string;
        schema?: string;
        routine?: string;
      };

      console.error("ACCEPT_DATABASE_FAILURE", {
        message: diagnostic.message,
        code: diagnostic.code,
        detail: diagnostic.detail,
        constraint: diagnostic.constraint,
        schema: diagnostic.schema,
        table: diagnostic.table,
        column: diagnostic.column,
        routine: diagnostic.routine,
      });

      const code = diagnostic.code;

      if (code === "40001") {
        throw new SellingError(
          409,
          "INCOMING_ORDER_CONFLICT",
          "Incoming order was updated concurrently",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}





