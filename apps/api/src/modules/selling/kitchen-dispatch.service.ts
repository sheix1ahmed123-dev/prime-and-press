import { randomUUID } from "node:crypto";
import type { Pool } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "./selling.service.js";
import { resolveKitchenStations } from "./kitchen-routing.js";
import { dispatchSchema } from "./kitchen-dispatch.schemas.js";

export class KitchenDispatchService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  async dispatch(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = dispatchSchema.parse(raw);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey,
      ).authorize(token, "selling.orders.dispatch");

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

      const orderResult = await client.query(
        `SELECT id,status,payment_status,version
         FROM selling.orders
         WHERE company_id = $1 AND branch_id = $2
           AND id = $3
         FOR UPDATE`,
        [companyId, branchId, input.orderId],
      );

      const order = orderResult.rows[0];

      if (!order ||
          order.status !== "DRAFT" ||
          order.payment_status !== "UNPAID" ||
          Number(order.version) !== input.version) {
        throw new SellingError(
          409, "ORDER_NOT_DISPATCHABLE",
          "Current unpaid draft order required",
        );
      }

      const itemsResult = await client.query(
        `SELECT
           l.id AS line_id,
           l.item_name,l.variant_name,
           l.quantity::text,l.instructions,
           l.recipe_version_id,
           i.id AS menu_item_id,i.category_id
         FROM selling.order_items l
         JOIN menu.item_variants v
           ON v.company_id = l.company_id
          AND v.id = l.variant_id
         JOIN menu.items i
           ON i.company_id = v.company_id
          AND i.id = v.item_id
         WHERE l.company_id = $1
           AND l.branch_id = $2
           AND l.order_id = $3
           AND l.status = 'DRAFT'
         ORDER BY l.id
         FOR UPDATE OF l`,
        [companyId, branchId, input.orderId],
      );

      if (!itemsResult.rowCount ||
          itemsResult.rows.length > 100) {
        throw new SellingError(
          409, "INVALID_DISPATCH_ITEMS",
          "Valid draft order lines required",
        );
      }

      const items = itemsResult.rows;

      const routes = await resolveKitchenStations(
        client,
        companyId,
        branchId,
        items.map(item => ({
          orderLineId: item.line_id,
          menuItemId: item.menu_item_id,
          categoryId: item.category_id,
        })),
      );

      const tickets = new Map<string, string>();

      for (const route of routes) {
        if (!tickets.has(route.stationId)) {
          tickets.set(route.stationId, randomUUID());
        }
      }

      // Create one ticket per selected kitchen station.

      for (const [stationId, ticketId] of tickets) {
        await client.query(
          `INSERT INTO kitchen.tickets (
             id,company_id,branch_id,order_id,
             station_id,dispatch_id,status
           )
           VALUES ($1,$2,$3,$4,$5,$6,'QUEUED')`,
          [
            ticketId, companyId, branchId,
            input.orderId, stationId,
            input.dispatchId,
          ],
        );
      }

      const itemMap = new Map(
        items.map(item => [item.line_id, item]),
      );

      const ticketItems = routes.map(route => {
        const item = itemMap.get(route.orderLineId)!;

        return {
          ticket_id: tickets.get(route.stationId),
          order_item_id: route.orderLineId,
          quantity: item.quantity,
          preparation_snapshot: {
            itemName: item.item_name,
            variantName: item.variant_name,
            instructions: item.instructions,
            recipeVersionId: item.recipe_version_id,
          },
        };
      });

      await client.query(
        `INSERT INTO kitchen.ticket_items (
           company_id,branch_id,order_id,
           ticket_id,order_item_id,quantity,
           preparation_snapshot,status
         )
         SELECT $1,$2,$3,
                x.ticket_id,x.order_item_id,x.quantity,
                x.preparation_snapshot,'QUEUED'
         FROM jsonb_to_recordset($4::jsonb) AS x(
           ticket_id uuid,
           order_item_id uuid,
           quantity numeric,
           preparation_snapshot jsonb
         )`,
        [
          companyId, branchId, input.orderId,
          JSON.stringify(ticketItems),
        ],
      );

      const updatedItems = await client.query(
        `UPDATE selling.order_items
         SET status = 'SENT',version = version + 1
         WHERE company_id = $1 AND branch_id = $2
           AND order_id = $3 AND status = 'DRAFT'`,
        [companyId, branchId, input.orderId],
      );

      if (updatedItems.rowCount !== items.length) {
        throw new SellingError(
          409, "ITEM_CONFLICT",
          "Order lines changed during dispatch",
        );
      }

      await client.query(
        `INSERT INTO selling.order_item_status_history (
           company_id,branch_id,order_item_id,
           previous_status,new_status,actor_user_id,reason
         )
         SELECT $1,$2,id,'DRAFT','SENT',$3,'Kitchen dispatch'
         FROM unnest($4::uuid[]) AS id`,
        [
          companyId, branchId, actor,
          items.map(item => item.line_id),
        ],
      );

      const updatedOrder = await client.query(
        `UPDATE selling.orders
         SET status = 'CONFIRMED',
             version = version + 1,
             updated_at = now()
         WHERE company_id = $1 AND branch_id = $2
           AND id = $3 AND version = $4
         RETURNING id,status,version`,
        [
          companyId, branchId,
          input.orderId, input.version,
        ],
      );

      if (!updatedOrder.rowCount) {
        throw new SellingError(
          409, "ORDER_CONFLICT", "Order changed",
        );
      }

      await client.query(
        `INSERT INTO selling.order_status_history (
           company_id,branch_id,order_id,
           previous_status,new_status,actor_user_id,reason
         )
         VALUES ($1,$2,$3,'DRAFT','CONFIRMED',$4,'Kitchen dispatch')`,
        [companyId, branchId, input.orderId, actor],
      );

      const result = {
        ...updatedOrder.rows[0],
        dispatchId: input.dispatchId,
        ticketCount: tickets.size,
        itemCount: items.length,
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,after_data
         )
         VALUES (
           $1,$2,'STAFF','selling.order.dispatch',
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
          409, "DISPATCH_CONFLICT",
          "Kitchen dispatch conflict",
        );
      }

      if (["23503", "23514", "23502"].includes(code ?? "")) {
        throw new SellingError(
          400, "INVALID_DISPATCH",
          "Dispatch violates a business constraint",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}