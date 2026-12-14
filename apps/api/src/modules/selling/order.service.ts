import { randomUUID } from "node:crypto";
import type { Pool } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "./selling.service.js";
import { orderRequestSchema } from "./order-pricing.js";
import { resolveOrderPrices } from "./order-price-resolver.js";
import { resolveKitchenStations } from "./kitchen-routing.js";

export class OrderService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  async create(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = orderRequestSchema.parse(raw);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey,
      ).authorize(token, "selling.orders.create");

      const companyId = auth.scope.companyId;
      const branchId = input.branchId;
      const actor = auth.userId;

      if (!auth.scope.companyWide &&
          !auth.scope.branchIds.includes(branchId)) {
        throw new SellingError(
          403, "BRANCH_ACCESS_DENIED",
          "Branch access denied",
        );
      }

      const branchResult = await client.query(
        `SELECT currency_code,
                (
                  (now() AT TIME ZONE timezone)
                  - (business_day_cutoff - TIME '00:00')
                )::date::text AS business_date
         FROM organization.branches
         WHERE company_id = $1 AND id = $2
           AND status = 'ACTIVE'`,
        [companyId, branchId],
      );

      const branch = branchResult.rows[0];

      if (!branch) {
        throw new SellingError(
          400, "INVALID_BRANCH",
          "Active branch required",
        );
      }

      // Validate the dining session.

      if (input.sessionId) {
        const session = await client.query(
          `SELECT id FROM dining.table_sessions
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3 AND status = 'OPEN'
           FOR UPDATE`,
          [companyId, branchId, input.sessionId],
        );

        if (!session.rowCount) {
          throw new SellingError(
            409, "SESSION_UNAVAILABLE",
            "Open dining session required",
          );
        }

        const occupancy = await client.query(
          `SELECT id FROM dining.table_session_members
           WHERE company_id = $1 AND branch_id = $2
             AND session_id = $3
             AND released_at IS NULL`,
          [companyId, branchId, input.sessionId],
        );

        if (!occupancy.rowCount) {
          throw new SellingError(
            409, "SESSION_EMPTY",
            "Occupied table required",
          );
        }
      }

      // Validate the POS shift.

      if (input.shiftId) {
        const shift = await client.query(
          `SELECT id FROM pos.shifts
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3 AND status = 'OPEN'
             AND cashier_id = $4
             AND currency_code = $5
             AND business_date = $6::date`,
          [
            companyId, branchId, input.shiftId,
            actor, branch.currency_code,
            branch.business_date,
          ],
        );

        if (!shift.rowCount) {
          throw new SellingError(
            409, "SHIFT_UNAVAILABLE",
            "Current cashier shift required",
          );
        }
      }

      // Resolve all prices from the database.

      const pricing = await resolveOrderPrices(
        client,
        companyId,
        branchId,
        branch.currency_code,
        input.items,
      );

      const menuItemIds = [...new Set(
        pricing.items.map(item => item.menuItemId),
      )];

      // Required modifiers cannot be silently skipped.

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
        [companyId, menuItemIds],
      );

      if (requiredModifiers.rowCount) {
        throw new SellingError(
          409, "MODIFIERS_REQUIRED",
          "Required modifier selection is not enabled yet",
        );
      }

      // Resolve published recipe snapshots.

      const variantIds = [...new Set(
        pricing.items.map(item => item.variantId),
      )];

      const recipes = await client.query(
        `SELECT r.variant_id,v.id AS recipe_version_id
         FROM recipes.recipes r
         JOIN recipes.recipe_versions v
           ON v.company_id = r.company_id
          AND v.recipe_id = r.id
         WHERE r.company_id = $1
           AND r.variant_id = ANY($2::uuid[])
           AND r.status = 'ACTIVE'
           AND v.status = 'PUBLISHED'`,
        [companyId, variantIds],
      );

      const recipeMap = new Map<string, string>();

      for (const row of recipes.rows) {
        if (recipeMap.has(row.variant_id)) {
          throw new SellingError(
            409, "AMBIGUOUS_RECIPE",
            "Multiple published recipes found",
          );
        }

        recipeMap.set(
          row.variant_id,
          row.recipe_version_id,
        );
      }

      for (const item of pricing.items) {
        if (item.trackInventory &&
            !recipeMap.has(item.variantId)) {
          throw new SellingError(
            409, "RECIPE_REQUIRED",
            "Published recipe required",
          );
        }
      }

      // Temporary non-fiscal order reference.
      // Final branch numbering engine remains pending.

      const orderNumber = input.orderId;

      const order = await client.query(
        `INSERT INTO selling.orders (
           id,company_id,branch_id,session_id,
           shift_id,created_by,order_number,
           channel,order_type,status,payment_status,
           currency_code,business_date,
           subtotal_minor,discount_minor,
           service_charge_minor,tax_minor,
           rounding_minor,total_minor
         )
         VALUES (
           $1,$2,$3,$4,$5,$6,$7,$8,$9,
           'DRAFT','UNPAID',$10,$11,
           $12,0,0,0,0,$12
         )
         RETURNING id,branch_id,order_number,
                   status,payment_status,version`,
        [
          input.orderId,
          companyId,
          branchId,
          input.sessionId ?? null,
          input.shiftId ?? null,
          actor,
          orderNumber,
          input.channel,
          input.orderType,
          branch.currency_code,
          branch.business_date,
          pricing.subtotalMinor,
        ],
      );

      const instructions = new Map(
        input.items.map(item => [
          item.itemId,
          item.instructions ?? null,
        ]),
      );

      // Persist all order lines in one SQL statement.

      const snapshots = pricing.items.map(item => ({
        id: item.orderLineId,
        variant_id: item.variantId,
        recipe_version_id:
          recipeMap.get(item.variantId) ?? null,
        item_name: item.itemName,
        variant_name: item.variantName,
        quantity: item.quantity,
        unit_price_minor: item.unitPriceMinor,
        subtotal_minor: item.subtotalMinor,
        instructions:
          instructions.get(item.orderLineId) ?? null,
      }));

      await client.query(
        `INSERT INTO selling.order_items (
           id,company_id,branch_id,order_id,
           variant_id,recipe_version_id,
           item_name,variant_name,quantity,
           unit_price_minor,subtotal_minor,
           discount_minor,tax_minor,total_minor,
           instructions,status
         )
         SELECT
           x.id,$1,$2,$3,
           x.variant_id,x.recipe_version_id,
           x.item_name,x.variant_name,x.quantity,
           x.unit_price_minor,x.subtotal_minor,
           0,0,x.subtotal_minor,
           x.instructions,'DRAFT'
         FROM jsonb_to_recordset($4::jsonb) AS x(
           id uuid,
           variant_id uuid,
           recipe_version_id uuid,
           item_name text,
           variant_name text,
           quantity numeric,
           unit_price_minor bigint,
           subtotal_minor bigint,
           instructions text
         )`,
        [
          companyId, branchId, input.orderId,
          JSON.stringify(snapshots),
        ],
      );

      const result = {
        ...order.rows[0],
        currencyCode: branch.currency_code,
        subtotalMinor: pricing.subtotalMinor,
        itemCount: snapshots.length,
        taxCalculated: false,
        settlementEnabled: false,
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,after_data
         )
         VALUES (
           $1,$2,'STAFF','selling.order.create',
           'selling.orders',$3,$4,'SUCCESS',$5::jsonb
         )`,
        [
          companyId, actor, input.orderId,
          requestId ?? null,
          JSON.stringify(result),
        ],
      );

      await client.query("COMMIT");

      return result;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as { code?: string }).code;

      if (["23505", "40001", "40P01"].includes(code ?? "")) {
        throw new SellingError(
          409, "ORDER_CONFLICT",
          "Order conflicts with an existing transaction",
        );
      }

      if (["23503", "23514", "23502", "22001", "22003"]
          .includes(code ?? "")) {
        throw new SellingError(
          400, "INVALID_ORDER",
          "Order violates a business constraint",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}